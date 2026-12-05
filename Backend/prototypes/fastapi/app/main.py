from contextlib import asynccontextmanager
from urllib.parse import quote
import logging
from fastapi import FastAPI, Depends, UploadFile, File, Response, Request
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import text, select
from sqlalchemy.orm import Session
from .config import settings
from .db import engine, get_session
from .models import Document, Vehicle, StaffProfile, now
from .security import Actor, get_actor, fail, require, operational
from .domain import workspace, scoped, audit, ACTIVE
from . import auth, commands, tracking, geo
from .seed import seed_demo

@asynccontextmanager
async def lifespan(app):
    with engine.connect() as connection:connection.execute(text('SELECT 1'))
    seed_demo()
    yield

app=FastAPI(title='Sarathy',version='0.2.0',lifespan=lifespan,docs_url='/docs' if settings.environment!='production' else None,redoc_url=None)
app.add_middleware(CORSMiddleware,allow_origins=[x.strip() for x in settings.cors_origins.split(',') if x.strip()],allow_credentials=True,allow_methods=['GET','POST','PUT'],allow_headers=['Authorization','Content-Type'])

@app.middleware('http')
async def headers(request:Request,call_next):
    response=await call_next(request)
    response.headers['X-Content-Type-Options']='nosniff'
    response.headers['Referrer-Policy']='no-referrer'
    if '/maps/style' in request.url.path or request.url.path=='/api/v1/maps/config':response.headers['Cache-Control']='public, max-age=3600'
    else:response.headers['Cache-Control']='no-store'
    return response

for router in [auth.router,commands.router,tracking.router,geo.router]:app.include_router(router,prefix='/api/v1')

@app.get('/healthz')
def health(db:Session=Depends(get_session)):
    db.execute(text('SELECT 1'));return {'status':'ok','service':'Sarathy','storage':'PostgreSQL'}

@app.get('/api/v1/workspace')
def get_workspace(actor:Actor=Depends(get_actor),db:Session=Depends(get_session)):
    tracking.heartbeat(db,actor);db.commit()
    return workspace(db,actor)

def allowed_document(db,actor,id,write=False):
    doc=scoped(db,Document,id,actor)
    if doc.staff_id:
        if write:
            if actor.user_id!=doc.staff_id:fail(403,'Upload your own personal documents.')
        elif actor.role!='schoolAdmin' and actor.user_id!=doc.staff_id:fail(404,'Document not found.')
    else:
        require(actor,'schoolAdmin','fleetManager','driver')
        if write:require(actor,'schoolAdmin','fleetManager');operational(db,actor)
        elif actor.role=='driver':
            if doc.vehicle_id not in {v['id'] for v in workspace(db,actor)['vehicles']}:fail(404,'Document not found.')
    return doc

@app.get('/api/v1/documents/{id}/file')
def download(id:str,actor:Actor=Depends(get_actor),db:Session=Depends(get_session)):
    doc=allowed_document(db,actor,id)
    if not doc.content:fail(404,'No file has been uploaded.')
    return Response(content=doc.content,media_type=doc.content_type,headers={'Content-Disposition':"inline; filename*=UTF-8''"+quote(doc.file_name,safe='')})

@app.put('/api/v1/documents/{id}/file')
async def upload(id:str,file:UploadFile=File(...),actor:Actor=Depends(get_actor),db:Session=Depends(get_session)):
    doc=allowed_document(db,actor,id,True)
    data=await file.read(10*1024*1024+1)
    if not data or len(data)>10*1024*1024:fail(422,'Choose a file between 1 byte and 10 MB.')
    media='image/png' if data.startswith(b'\x89PNG\r\n\x1a\n') else 'image/jpeg' if data.startswith(b'\xff\xd8\xff') else 'application/pdf' if data.startswith(b'%PDF-') else None
    if not media:fail(422,'Upload a PNG, JPEG or PDF document.')
    if doc.status in {'Verified','Superseded'}:fail(409,'Create a replacement version before uploading a verified document.')
    doc.content=data;doc.content_type=media;doc.file_name=(file.filename or 'document').replace('/','_').replace('\\','_')[:200];doc.status='Uploaded';doc.reviewed_by=None
    if doc.vehicle_id:
        vehicle=scoped(db,Vehicle,doc.vehicle_id,actor);vehicle.approved=False;vehicle.status='Under Review'
    elif doc.staff_id:
        profile=db.get(StaffProfile,(actor.school_id,doc.staff_id));profile.status='Submitted'
    school=db.get(__import__('app.models',fromlist=['School']).School,actor.school_id);school.revision+=1
    audit(db,actor,'Document file uploaded',doc.id,'Stored in PostgreSQL; independent review required.');db.commit()
    return {'workspace':workspace(db,actor),'result':{'id':doc.id}}
