"""Create St. Carlos once. Never reset an existing tenant on startup."""
import json
from datetime import datetime, time, timedelta, date, timezone
from zoneinfo import ZoneInfo
from pathlib import Path
from sqlalchemy import select, text
from .db import SessionLocal
from .models import *
from .security import passwords
from .config import settings
from .domain import route_view

RESOURCES=Path(__file__).resolve().parents[1]/'resources'
DEMO_ID='SCH-DEMO-001'
COORDS={
 's11':(10.0123,76.3371),'s12':(10.0155,76.3480),'s13':(10.0176,76.3624),'s14':(10.0213,76.3692),
 's21':(10.0265,76.3074),'s22':(10.0051,76.3062),'s23':(10.0117,76.3443),'s24':(10.0213,76.3692),
 's31':(10.0471,76.3308),'s32':(10.0402,76.3432),'s33':(10.0289,76.3545),'s34':(10.0213,76.3692),
}

def seed_demo():
    if not settings.demo_enabled:return False
    fixture=json.loads((RESOURCES/'demo-scenario.json').read_text())
    with SessionLocal() as db:
        # Concurrent Render workers must not race to create the permanent fixture.
        db.execute(text("SELECT pg_advisory_xact_lock(714290013)"))
        if db.get(School,DEMO_ID):return False
        school=School(id=DEMO_ID,name=fixture['school']['name'],is_demo=True,status='Active',settings={**{k:v for k,v in fixture['school'].items() if k not in {'id','name','status'}},'onboarded':True,'fictional':True,'demoSeedVersion':1})
        db.add(school);db.flush()
        encoded=passwords.hash('Sarathy@123')
        for a in fixture['accounts']:
            db.add(User(id=a['id'],name=a['name'],email=a['email'].lower(),phone=a.get('phone'),password_hash=encoded,contact_verified=True,active=True,demo_account=True))
        db.flush()
        for a in fixture['accounts']:
            db.add(Membership(user_id=a['id'],school_id=DEMO_ID,role=a['role'],active=True,primary=a['role']=='schoolAdmin'))
        for s in fixture['staff']:
            db.add(StaffProfile(school_id=DEMO_ID,user_id=s['id'],role=s['role'],status=s['status'].title(),identity_document='FICTIONAL-ID-'+s['id'],licence='DEMO-KL-2025-'+s['id'] if s['role']=='driver' else '',licence_expiry=date.fromisoformat(s['licenceExpiry']) if s.get('licenceExpiry') else None,reason=s.get('restriction','')))
        for r in fixture['routes']:
            db.add(Route(id=r['id'],school_id=DEMO_ID,name=r['name'],code=r['code'],distance=f"{r['distanceKm']} km",geometry=None))
        for v in fixture['vehicles']:
            db.add(Vehicle(id=v['id'],school_id=DEMO_ID,registration=v['registration'],status='Operational' if v['approved'] else 'Restricted',approved=v['approved'],odometer=v['odometer'],data={'name':v['name'],'model':v['model'],'seats':v['capacity'],'driverId':v['driverId'],'attendantId':v['attendantId'],'photo':True,'manufacturer':'Tata Motors','year':2024,'chassis':'FICTIONAL-CHASSIS-'+v['id'],'engine':'FICTIONAL-ENGINE-'+v['id'],'ownership':'School owned','stage':4,'fuelPercent':72}))
        db.flush()
        for r in fixture['routes']:
            for pos,s in enumerate(r['stops']):
                lat,lon=COORDS.get(s['id'],(10.0213,76.3692))
                db.add(RouteStop(id=s['id'],route_id=r['id'],position=pos,name=s['name'],time=s['time'],latitude=lat,longitude=lon))
        for c in fixture['children']:
            route=next(r for r in fixture['routes'] if r['id']==c['routeId']);stop=next(s for s in route['stops'] if s['id']==c['stopId'])
            db.add(Student(id=c['id'],school_id=DEMO_ID,name=c['name'],class_name=c['className'],admission=c['admissionNumber'],route_id=c['routeId'],stop=stop['name']))
        db.flush()
        for c in fixture['children']:
            for parent in c['parentIds']:db.add(GuardianLink(school_id=DEMO_ID,student_id=c['id'],guardian_id=parent,approved=True))
        today=now().astimezone(ZoneInfo('Asia/Kolkata')).date()
        for t in fixture['trips']:
            date_=today-timedelta(days=1) if t['status']=='completed' else today
            at=lambda clock:datetime.combine(date_,time.fromisoformat(clock),ZoneInfo('Asia/Kolkata')).astimezone(timezone.utc)
            # Historical active mock becomes scheduled. No fabricated live telemetry.
            status='scheduled' if t['status']=='active' else t['status']
            db.add(Trip(id=t['id'],school_id=DEMO_ID,route_id=t['routeId'],vehicle_id=t['vehicleId'],driver_id=t['driverId'],attendant_id=t['attendantId'],title=t['title'],start_time=at(t['startTime']),end_time=at(t['endTime']),status=status,driver_confirmed=t['driverConfirmed'] if status=='completed' else False,attendant_confirmed=t['attendantConfirmed'] if status=='completed' else False,driver_completed=t['driverCompletion'],attendant_completed=t['attendantCompletion'],operational_status='On schedule',delay_minutes=0,recurring=t.get('recurring',False),location_mode='gps',route_snapshot=route_view(db,db.get(Route,t['routeId'])) if status=='completed' else None,notes=[]))
        for v in fixture['vehicles']:
            for name,filename in [('Registration certificate','registration.png'),('Insurance','insurance.png'),('Fitness certificate','fitness.png')]:
                db.add(Document(id='doc-'+v['id']+'-'+filename[:-4],school_id=DEMO_ID,vehicle_id=v['id'],name=name,number='FICTIONAL-'+v['id']+'-'+filename[:-4],expiry=today+timedelta(days=365) if v['approved'] else today-timedelta(days=3),status='Verified' if v['approved'] else 'Expired',version=1,file_name='FICTIONAL-'+filename,content_type='image/png',content=(RESOURCES/'demo-assets'/filename).read_bytes(),uploaded_by='manager-1',reviewed_by='admin-1'))
        db.add(Announcement(id='ann1',school_id=DEMO_ID,title='Welcome to the permanent St. Carlos demo',message='This fictional school is a persistent testing environment. Changes and trip history are retained. GPS sharing begins only when the assigned Driver enables it.',status='Published',history=[],time=now()))
        db.add(Notification(school_id=DEMO_ID,title='Permanent demo workspace',message='St. Carlos data is stored in PostgreSQL and survives application restarts.'))
        db.add(Audit(school_id=DEMO_ID,actor_id=None,action='Permanent demo school created',record_id=DEMO_ID,detail='One-time seed. All people, documents and school coordinates are fictional. No live location has been fabricated.'))
        db.commit();return True

if __name__=='__main__':print('Created permanent demo school.' if seed_demo() else 'Existing demo school preserved.')
