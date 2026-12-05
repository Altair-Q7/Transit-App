from datetime import datetime, date, timedelta, timezone
from zoneinfo import ZoneInfo
import hashlib, json, secrets, math
from pathlib import Path
from fastapi import APIRouter, Depends
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import select, or_, delete, update
from sqlalchemy.orm import Session
from sqlalchemy.exc import IntegrityError
from .db import get_session
from .models import *
from .security import *
from .domain import *

router=APIRouter(tags=['school workflows'])
class Command(BaseModel):
    model_config=ConfigDict(extra='forbid')
    name:str=Field(max_length=80)
    payload:dict=Field(default_factory=dict)
    idempotencyKey:str=Field(min_length=8,max_length=100)
    expectedVersion:int|None=None

def clean(p,*keys):
    unknown=set(p)-set(keys)
    if unknown:fail(422,'Unexpected fields: '+', '.join(sorted(unknown)))

def text(p,key,default=None):
    value=p.get(key,default)
    if not isinstance(value,str) or not value.strip():fail(422,f'Enter {key}.')
    if len(value)>10000:fail(422,f'{key} is too long.')
    return value.strip()

def dt(value,zone='Asia/Kolkata'):
    try:value=datetime.fromisoformat(str(value).replace('Z','+00:00'))
    except (ValueError,TypeError):fail(422,'Enter a valid ISO date and time.')
    return (value.replace(tzinfo=ZoneInfo(zone)) if value.tzinfo is None else value).astimezone(timezone.utc)

def day(value):
    try:return date.fromisoformat(str(value)[:10])
    except (ValueError,TypeError):fail(422,'Enter a valid ISO date.')

def new_user(db, actor, p, role):
    email=email_key(text(p,'email'));phone=phone_key(p.get('phone','')) or None
    if '@' not in email or '.' not in email.split('@')[-1]:fail(422,'Enter a valid email address.')
    if phone and not 10<=len(phone)<=15:fail(422,'Enter a valid phone number.')
    if db.scalar(select(User).where(or_(User.email==email,User.phone==phone if phone else False))):fail(409,'This contact already has an account. Use its existing school relationship.')
    user=User(id=uid('user-'),name=text(p,'name'),email=email,phone=phone,contact_verified=False,demo_account=actor.is_demo)
    db.add(user);db.flush()
    primary=role=='schoolAdmin' and not db.scalar(select(Membership).where(Membership.school_id==actor.school_id,Membership.role=='schoolAdmin'))
    member=Membership(user_id=user.id,school_id=actor.school_id,role=role,active=role!='schoolAdmin',primary=primary)
    db.add(member)
    raw=secrets.token_urlsafe(32)
    invitation=Invitation(school_id=actor.school_id,user_id=user.id,token_hash=digest(raw),expires_at=now()+timedelta(hours=48),created_by=actor.user_id)
    db.add(invitation)
    db.add(Outbox(recipient=user.email,subject='Invitation to Sarathy',body=f'Your school invited you to Sarathy. Invitation reference: {raw}. Use the invited contact. Expires {invitation.expires_at.isoformat()}.'))
    return user,{'accountId':user.id,'email':user.email,'code':raw,'expiresAt':invitation.expires_at.isoformat(),'accepted':False}

def document_fixture(name):
    folder=Path(__file__).resolve().parents[2]/'Frontend/mobile/assets'
    if not folder.exists():folder=Path(__file__).resolve().parents[1]/'resources/demo-assets'
    filename='insurance.png' if 'insurance' in name.lower() else 'fitness.png' if 'fitness' in name.lower() else 'registration.png'
    path=folder/filename
    return path.read_bytes() if path.exists() else None

def write_document(db,actor,vehicle,p):
    name=text(p,'type',p.get('name'))
    expiry=day(p['expiry'])
    if expiry<now().date():fail(422,'Expiry must not be in the past.')
    old=list(db.scalars(select(Document).where(Document.vehicle_id==vehicle.id,Document.name==name)))
    for d in old:
        if d.status!='Superseded':d.status='Superseded'
    content=document_fixture(name) if actor.is_demo and p.get('demoAsset',True) else None
    document=Document(id=uid('doc-'),school_id=actor.school_id,vehicle_id=vehicle.id,name=name,number=text(p,'number'),expiry=expiry,status='Uploaded',uploaded_by=actor.user_id,content=content,content_type='image/png' if content else '',file_name='Fictional '+name+'.png' if content else '',version=max([d.version for d in old],default=0)+1)
    db.add(document);vehicle.approved=False;vehicle.status='Under Review'
    return {'id':document.id}

def trip_from_payload(db,actor,p,id=None):
    school=db.get(School,actor.school_id)
    trip=Trip(id=id or p.get('id') or uid('TRP-'),school_id=actor.school_id,route_id=text(p,'routeId'),vehicle_id=text(p,'vehicleId'),driver_id=text(p,'driverId'),attendant_id=text(p,'attendantId'),title=text(p,'title','School journey'),start_time=dt(p['startTime'],school.timezone),end_time=dt(p['endTime'],school.timezone),status='scheduled',driver_confirmed=False,attendant_confirmed=False,driver_completed=False,attendant_completed=False,location_mode='gps',operational_status='On schedule',delay_minutes=0,recurring=bool(p.get('recurring')),notes=[])
    if trip.end_time<=trip.start_time:fail(422,'Arrival must follow departure.')
    return trip

@router.post('/commands')
def execute(body:Command,actor:Actor=Depends(get_actor),db:Session=Depends(get_session)):
    # One transaction lock per school serialises conflicting fleet allocations.
    school=db.scalar(select(School).where(School.id==actor.school_id).with_for_update())
    encoded=json.dumps({'name':body.name,'payload':body.payload,'school':actor.school_id,'role':actor.role},sort_keys=True,default=str)
    body_hash=hashlib.sha256(encoded.encode()).hexdigest()
    receipt=db.get(CommandReceipt,(actor.user_id,body.idempotencyKey))
    if receipt:
        if receipt.body_hash!=body_hash:fail(409,'This request ID was already used for different data.')
        return {'workspace':workspace(db,actor),'result':receipt.result,'revision':school.revision,'replayed':True}
    if body.expectedVersion is not None and body.expectedVersion!=school.revision:fail(409,'School data changed. Refresh and review the latest record before saving.')
    p=body.payload;n=body.name;result={}
    if school.status!='Active' and actor.role!='superAdmin' and n not in {'school.profile','school.onboardingComplete','notification.read','notification.readAll'}:fail(403,'This school is not active for operations.')
    for key in {'approve','approved','active','required','submit','complete','passed','notifyParents','withdraw','recurring','demoAsset','attendantUnavailable'} & p.keys():
        if not isinstance(p[key],bool):fail(422,key+' must be true or false.')
    required={
      'trip.save':{'routeId','vehicleId','driverId','attendantId','startTime','endTime'},
      'trip.recurring':{'routeId','vehicleId','driverId','attendantId','startTime','endTime','until','weekdays'},
      'vehicle.document.submit':{'vehicleId','number','expiry'},'staff.submit':{'id','identity'},
      'student.save':{'name','className','routeId','stop'},'route.save':{'name','stops'},
    }.get(n,set())
    if required-p.keys():fail(422,'Missing required fields: '+', '.join(sorted(required-p.keys())))
    for key in {'cost','reading','odometer','litres','seats','capacity','delayMinutes','year'} & p.keys():
        if type(p[key]) not in {int,float} or not math.isfinite(p[key]):fail(422,key+' must be a finite number.')
    if n.startswith('trip.'):
        if n in {'trip.save','trip.recurring'}:
            require(actor,'schoolAdmin','fleetManager');operational(db,actor)
            clean(p,'id','editingId','routeId','vehicleId','driverId','attendantId','title','startTime','endTime','recurring','until','weekdays')
            editing=p.get('editingId');existing=scoped(db,Trip,editing,actor) if editing else None
            if existing and existing.status not in {'scheduled','ready'}:fail(409,'Only an unstarted trip may be rescheduled.')
            new=trip_from_payload(db,actor,p,existing.id if existing else None)
            candidates=[new]
            if n=='trip.recurring':
                until=day(p['until']);weekdays=set(p.get('weekdays',[]));candidates=[]
                if not weekdays or any(not isinstance(x,int) or x<1 or x>7 for x in weekdays):fail(422,'Select valid weekdays.')
                if (until-new.start_time.date()).days>60 or until<new.start_time.date():fail(422,'Select a recurrence range of at most 60 days.')
                cursor=new.start_time.astimezone(ZoneInfo(school.timezone))
                while cursor.date()<=until:
                    if cursor.isoweekday() in weekdays:
                        q={**p,'startTime':cursor.isoformat(),'endTime':(cursor+(new.end_time-new.start_time)).isoformat(),'recurring':True}
                        candidates.append(trip_from_payload(db,actor,q,uid('TRP-')))
                    cursor+=timedelta(days=1)
            if not candidates:fail(422,'The selected range contains no trips.')
            for item in candidates:
                problems=trip_issues(db,actor,item,ignore_id=existing.id if existing else None)
                if problems:fail(409,'\n'.join(problems))
                if existing:
                    for key in ['route_id','vehicle_id','driver_id','attendant_id','title','start_time','end_time']:setattr(existing,key,getattr(item,key))
                    existing.driver_confirmed=False;existing.attendant_confirmed=False;existing.status='scheduled'
                else:db.add(item)
                db.flush()
            result={'ids':[t.id for t in candidates]}
        else:
            clean(p,'id','actor','reason','attendantId','attendantUnavailable')
            t=require_trip(db,actor,text(p,'id'))
            if t.status in FINISHED:fail(409,'Completed and cancelled trip history cannot be changed.')
            if n=='trip.presence':
                require(actor,'driver','attendant');operational(db,actor)
                if t.status not in {'scheduled','ready','interrupted'}:fail(409,'Confirm presence before start or after a replacement.')
                if t.status=='interrupted' and actor.role!='attendant':fail(409,'Only the replacement attendant needs to confirm now.')
                if (actor.role=='driver' and t.driver_id!=actor.user_id) or (actor.role=='attendant' and t.attendant_id!=actor.user_id):fail(403,'Confirm only your own assigned presence.')
                problems=trip_issues(db,actor,t)
                if problems:fail(409,'\n'.join(problems))
                if actor.role=='driver':t.driver_confirmed=True
                else:t.attendant_confirmed=True
                if t.status!='interrupted' and t.driver_confirmed and t.attendant_confirmed:t.status='ready'
                from .tracking import heartbeat
                heartbeat(db,actor)
            elif n=='trip.start':
                require(actor,'driver');operational(db,actor)
                if t.driver_id!=actor.user_id:fail(403,'Only the assigned driver starts this trip.')
                if t.status!='ready':fail(409,'Both staff must independently confirm before start.')
                problems=trip_issues(db,actor,t,True)
                if problems:fail(409,'\n'.join(problems))
                if any(o.id!=t.id and o.status in ACTIVE and (o.vehicle_id==t.vehicle_id or o.driver_id==t.driver_id or o.attendant_id==t.attendant_id) for o in db.scalars(select(Trip).where(Trip.school_id==actor.school_id))):fail(409,'A vehicle or crew member already has an active trip.')
                from .tracking import both_online
                if not both_online(db,t):fail(409,'Both assigned crew must be online. Open their apps and refresh before starting.')
                t.status='active';t.route_snapshot=route_view(db,db.get(Route,t.route_id));notify(db,actor,'Trip started',t.title,t.route_id)
            elif n=='trip.complete':
                require(actor,'driver','attendant');operational(db,actor)
                if t.status not in ACTIVE:fail(409,'This trip has not started.')
                if actor.role=='driver' and t.driver_id==actor.user_id:t.driver_completed=True
                elif actor.role=='attendant' and t.attendant_id==actor.user_id:t.attendant_completed=True
                else:fail(403,'Confirm only your own assigned completion.')
                if t.driver_completed and t.attendant_completed:t.status='completed';notify(db,actor,'Trip completed',t.title,t.route_id)
                elif t.driver_completed:t.status='completionPending'
            elif n=='trip.resolve':
                require(actor,'schoolAdmin');reason=text(p,'reason')
                if t.status!='completionPending':fail(409,'Only pending completion can be resolved.')
                t.status='completed';t.notes=[*t.notes,'School resolution: '+reason];notify(db,actor,'Trip completed','School administrator resolved pending completion.',t.route_id)
            elif n=='trip.cancel':
                require(actor,'schoolAdmin','fleetManager');operational(db,actor);t.notes=[*t.notes,text(p,'reason','Cancelled by authorised fleet staff')];t.status='cancelled'
            elif n=='trip.interrupt':
                if actor.role=='driver' and t.driver_id!=actor.user_id:fail(403,'This is not your trip.')
                require(actor,'schoolAdmin','fleetManager','driver');operational(db,actor)
                if t.status!='active':fail(409,'Only an active trip may be interrupted.')
                t.interruption_reason=text(p,'reason');t.replacement_required=bool(p.get('attendantUnavailable')) or 'attendant' in t.interruption_reason.lower()
                t.status='interrupted';t.notes=[*t.notes,t.interruption_reason]
            elif n=='trip.replaceAttendant':
                require(actor,'schoolAdmin','fleetManager');operational(db,actor)
                if t.status!='interrupted':fail(409,'Stop safely and interrupt the trip before a crew replacement.')
                replacement=text(p,'attendantId');reason=text(p,'reason')
                if replacement==t.attendant_id:fail(422,'Choose a different verified attendant.')
                previous=t.attendant_id;t.attendant_id=replacement
                problems=trip_issues(db,actor,t)
                if problems:fail(409,'\n'.join(problems))
                t.attendant_confirmed=False;t.attendant_completed=False;t.replacement_required=False
                t.notes=[*t.notes,f'Attendant replaced: {previous} -> {replacement}. {reason}']
                notify(db,actor,'Crew update','A replacement attendant must confirm before the Driver resumes.',t.route_id)
            elif n=='trip.resume':
                require(actor,'driver');operational(db,actor)
                if t.driver_id!=actor.user_id or t.status!='interrupted':fail(409,'The assigned driver resumes an interrupted trip.')
                if t.replacement_required:fail(409,'Assign and confirm a verified replacement attendant before resuming.')
                from .tracking import both_online
                if not both_online(db,t):fail(409,'Both assigned crew must be online before resuming.')
                problems=trip_issues(db,actor,t,True)
                if problems:fail(409,'\n'.join(problems))
                t.status='active'
            else:fail(422,'Unknown trip action.')
            result={'id':t.id,'status':t.status}
    elif n=='staff.invite':
        require(actor,'schoolAdmin');clean(p,'name','email','phone','staffRole')
        role=p.get('staffRole')
        if role not in STAFF:fail(422,'Select a staff role.')
        user,invitation=new_user(db,actor,p,role)
        db.add(StaffProfile(school_id=actor.school_id,user_id=user.id,role=role,status='Not Submitted'))
        result={'id':user.id,'invitation':invitation}
    elif n=='staff.beginReview':
        require(actor,'schoolAdmin');clean(p,'id');profile=db.get(StaffProfile,(actor.school_id,text(p,'id')))
        if not profile:fail(404,'Staff record not found.')
        if profile.status!='Submitted':fail(409,'Only submitted documents can enter review.')
        profile.status='Under Review'
    elif n in {'staff.submit','staff.review','staff.suspend'}:
        clean(p,'id','identity','licence','expiry','approve','reason')
        id=text(p,'id');profile=db.get(StaffProfile,(actor.school_id,id))
        if not profile:fail(404,'Staff record not found.')
        if n=='staff.submit':
            if actor.role!='schoolAdmin' and actor.user_id!=id:fail(403,'Submit only your own documents.')
            if actor.role!='schoolAdmin' and (not db.get(User,id).contact_verified or profile.status=='Suspended'):fail(403,'Activate your account; suspended records need school intervention.')
            if any(t.status in ACTIVE and id in {t.driver_id,t.attendant_id} for t in db.scalars(select(Trip).where(Trip.school_id==actor.school_id))):fail(409,'Complete the active trip before replacement submissions.')
            profile.identity_document=text(p,'identity')
            if profile.role=='driver':
                expiry=day(p['expiry'])
                if expiry<=now().date():fail(422,'Provide a future licence expiry.')
                profile.licence=text(p,'licence');profile.licence_expiry=expiry
            profile.status='Submitted'
        elif n=='staff.review':
            require(actor,'schoolAdmin');profile.reason=text(p,'reason')
            if p.get('approve'):
                if not db.get(User,id).contact_verified or not profile.identity_document or (profile.role=='driver' and (not profile.licence_expiry or profile.licence_expiry<now().date())):fail(409,'Contact activation and valid submitted records are required.')
                profile.status='Verified'
            else:profile.status='Rejected'
        else:
            require(actor,'schoolAdmin');profile.reason=text(p,'reason');profile.status='Suspended'
            db.execute(update(LoginSession).where(LoginSession.user_id==id).values(revoked=True))
        result={'id':id,'status':profile.status}
    elif n=='student.save':
        require(actor,'schoolAdmin');clean(p,'id','name','className','admission','admissionNumber','routeId','stop')
        route=scoped(db,Route,text(p,'routeId'),actor);stop=text(p,'stop')
        if not db.scalar(select(RouteStop).where(RouteStop.route_id==route.id,RouteStop.name==stop)):fail(422,'Select a stop on the selected route.')
        item=scoped(db,Student,p['id'],actor) if p.get('id') else Student(id=uid('child-'),school_id=actor.school_id)
        item.name=text(p,'name');item.class_name=text(p,'className');item.admission=text(p,'admission',p.get('admissionNumber'));item.route_id=route.id;item.stop=stop
        db.add(item);result={'id':item.id}
    elif n=='guardian.invite':
        require(actor,'schoolAdmin');clean(p,'name','email','phone','childId');child=scoped(db,Student,text(p,'childId'),actor)
        user,invitation=new_user(db,actor,p,'parent');db.add(GuardianLink(school_id=actor.school_id,student_id=child.id,guardian_id=user.id,approved=False));result={'id':user.id,'invitation':invitation}
    elif n=='guardian.link':
        require(actor,'schoolAdmin');clean(p,'guardianId','childId','approved')
        child=scoped(db,Student,text(p,'childId'),actor);guardian=db.get(User,text(p,'guardianId'))
        member=db.scalar(select(Membership).where(Membership.school_id==actor.school_id,Membership.user_id==p['guardianId'],Membership.role=='parent'))
        if not guardian or not member:fail(404,'Guardian not found in this school.')
        if p.get('approved') and not guardian.contact_verified:fail(409,'Verify the invited contact before independently approving this relationship.')
        link=db.get(GuardianLink,(actor.school_id,child.id,guardian.id)) or GuardianLink(school_id=actor.school_id,student_id=child.id,guardian_id=guardian.id)
        link.approved=bool(p.get('approved'));db.add(link)
    elif n=='vehicle.draft':
        require(actor,'schoolAdmin');clean(p,'id','registration','manufacturer','model','year','capacity','seats','chassis','engine','ownership','driverId','attendantId','photo','stage','submit')
        id=p.get('id');item=db.get(Vehicle,id) if id else None
        if item and item.school_id!=actor.school_id:fail(404,'Vehicle not found.')
        if item and db.scalar(select(Trip).where(Trip.vehicle_id==item.id,Trip.status.in_(ACTIVE))):fail(409,'Complete the active trip before editing the vehicle.')
        item=item or Vehicle(id=id or uid('bus-'),school_id=actor.school_id,odometer=0)
        item.registration=text(p,'registration','Draft '+item.id)
        data={k:v for k,v in p.items() if k not in {'id','registration','submit'}}
        data['seats']=int(data.pop('capacity',data.get('seats',40)))
        if not 1<=data['seats']<=100:fail(422,'Capacity must be from 1 to 100.')
        item.data={**(item.data or {}),**data,'name':(item.data or {}).get('name','School bus'),'fuelPercent':(item.data or {}).get('fuelPercent',0)}
        item.approved=False;item.status='Under Review' if p.get('submit') else 'Draft';db.add(item);result={'id':item.id}
    elif n in {'vehicle.document.submit','vehicle.document.renew'}:
        require(actor,'schoolAdmin','fleetManager');operational(db,actor)
        clean(p,'vehicleId','type','name','number','expiry','demoAsset','id')
        if n.endswith('renew'):
            previous=scoped(db,Document,text(p,'id'),actor);vehicle=scoped(db,Vehicle,previous.vehicle_id,actor)
            p={**p,'type':previous.name,'number':p.get('number',previous.number),'expiry':p.get('expiry',(now().date()+timedelta(days=365)).isoformat())}
        else:vehicle=scoped(db,Vehicle,text(p,'vehicleId'),actor)
        result=write_document(db,actor,vehicle,p)
    elif n=='vehicle.document.review':
        require(actor,'schoolAdmin');clean(p,'id','approve','reason')
        item=scoped(db,Document,text(p,'id'),actor);item.reason=text(p,'reason')
        if p.get('approve') and (not item.content or not item.expiry or item.expiry<now().date() or item.status=='Superseded'):fail(409,'Upload a valid document before verification.')
        item.status='Verified' if p.get('approve') else 'Rejected';item.reviewed_by=actor.user_id
        vehicle=scoped(db,Vehicle,item.vehicle_id,actor);vehicle.approved=False;vehicle.status='Under Review'
    elif n=='vehicle.approve':
        require(actor,'schoolAdmin');clean(p,'id');item=scoped(db,Vehicle,text(p,'id'),actor)
        problems=vehicle_issues(db,school,item)
        if problems:fail(409,'\n'.join(problems))
        item.approved=True;item.status='Operational'
    elif n=='route.save':
        require(actor,'schoolAdmin');clean(p,'id','name','stops','code','distance')
        item=scoped(db,Route,p['id'],actor) if p.get('id') else Route(id=uid('route-'),school_id=actor.school_id,code=p.get('code','R'+uid()[:6]))
        if db.scalar(select(Trip).where(Trip.route_id==item.id,Trip.status.in_(ACTIVE))):fail(409,'Complete active trips before changing this route.')
        if not isinstance(p.get('stops'),list) or len(p['stops'])<2:fail(422,'Provide at least two ordered stops.')
        if db.get(Route,item.id):
            snapshot=route_view(db,item)
            for t in db.scalars(select(Trip).where(Trip.route_id==item.id,Trip.status.in_(FINISHED))):
                if not t.route_snapshot:t.route_snapshot=snapshot
        item.name=text(p,'name');item.code=p.get('code',item.code);item.distance=p.get('distance',item.distance or '');item.geometry=None;db.add(item);db.flush()
        db.execute(delete(RouteStop).where(RouteStop.route_id==item.id))
        for index,s in enumerate(p['stops']):
            clean(s,'name','time','latitude','longitude','id')
            if not {'latitude','longitude','name','time'}<=s.keys():fail(422,'Each stop needs a name, time, latitude and longitude.')
            latitude=s['latitude'];longitude=s['longitude']
            if type(latitude) not in {int,float} or type(longitude) not in {int,float} or not math.isfinite(latitude) or not math.isfinite(longitude):fail(422,'Coordinates must be finite numbers.')
            if not -90<=latitude<=90 or not -180<=longitude<=180:fail(422,'Invalid map coordinates.')
            try:datetime.strptime(s['time'],'%H:%M')
            except (ValueError,TypeError):fail(422,'Enter stop time as HH:MM.')
            db.add(RouteStop(route_id=item.id,position=index,name=text(s,'name'),time=s['time'],latitude=latitude,longitude=longitude))
        result={'id':item.id};notify(db,actor,'Route updated',item.name,item.id)
    elif n in {'maintenance.save','maintenance.complete','odometer.record','fuel.record','inspection.record'}:
        require(actor,'fleetManager','driver');operational(db,actor)
        clean(p,'id','vehicleId','title','date','type','description','cost','complete','reading','odometer','litres','details','passed')
        if n=='maintenance.complete':
            require(actor,'fleetManager');item=scoped(db,Maintenance,text(p,'id'),actor);item.complete=True
        else:
            v=scoped(db,Vehicle,text(p,'vehicleId',p.get('id')),actor)
            if actor.role=='driver' and v.data.get('driverId')!=actor.user_id and not db.scalar(select(Trip).where(Trip.vehicle_id==v.id,Trip.driver_id==actor.user_id,Trip.school_id==actor.school_id)):fail(403,'This is not your assigned vehicle.')
            reading=p.get('reading',p.get('odometer'))
            if reading is not None:
                if int(reading)<v.odometer:fail(409,'Odometer cannot decrease.')
                v.odometer=int(reading)
            if n=='fuel.record' and (float(p.get('litres',0))<=0 or float(p.get('cost',0))<0):fail(422,'Enter a valid fuel quantity and cost.')
            kind={'odometer.record':'Odometer','fuel.record':'Fuel','inspection.record':'Inspection'}.get(n,p.get('type','Service'))
            description=p.get('description') or p.get('details') or (f'{p.get("litres")} litres; {v.odometer} km' if n=='fuel.record' else f'Manual reading {v.odometer} km')
            item=Maintenance(id=uid('record-'),school_id=actor.school_id,vehicle_id=v.id,title=p.get('title',kind+' record'),type=kind,description=description,cost=float(p.get('cost',0)),complete=bool(p.get('complete',n!='maintenance.save')),date=dt(p['date']) if p.get('date') else now())
            if float(item.cost)<0:fail(422,'Cost cannot be negative.')
            if n=='inspection.record' and not p.get('passed'):
                v.status='Restricted';v.approved=False;item.complete=False
            db.add(item);result={'id':item.id}
    elif n=='incident.report':
        require(actor,'schoolAdmin','fleetManager','driver','attendant');operational(db,actor)
        clean(p,'tripId','type','description','notifyParents','delayMinutes')
        t=require_trip(db,actor,text(p,'tripId'))
        if t.status in FINISHED:fail(409,'Do not change completed trip history.')
        item=Incident(id=uid('INC-'),school_id=actor.school_id,trip_id=t.id,type=text(p,'type'),description=text(p,'description'),reporter_id=actor.user_id)
        t.operational_status=item.type;t.delay_minutes=max(0,int(p.get('delayMinutes',0)))
        db.add(item);result={'id':item.id}
        if p.get('notifyParents'):notify(db,actor,'Trip update',item.type+': '+item.description,t.route_id)
    elif n=='incident.resolve':
        require(actor,'schoolAdmin','fleetManager');operational(db,actor);clean(p,'id','resolution')
        item=scoped(db,Incident,text(p,'id'),actor);item.resolution=text(p,'resolution');item.resolved=True
    elif n in {'announcement.save','announcement.withdraw'}:
        require(actor,'schoolAdmin');clean(p,'id','title','message','routeId','withdraw','status')
        item=scoped(db,Announcement,p['id'],actor) if p.get('id') else Announcement(id=uid('ann-'),school_id=actor.school_id,history=[])
        old={'title':item.title,'message':item.message,'status':item.status} if item.title else {}
        if p.get('routeId'):scoped(db,Route,p['routeId'],actor)
        item.title=text(p,'title',item.title);item.message=text(p,'message',item.message);item.route_id=p.get('routeId')
        item.status='Withdrawn' if n.endswith('withdraw') or p.get('withdraw') else p.get('status','Published')
        if item.status not in {'Draft','Published','Withdrawn'}:fail(422,'Invalid publication state.')
        item.time=now();item.history=[*(item.history or []),{'at':now().isoformat(),'actor':actor.user_id,'before':old,'after':item.status}]
        db.add(item);result={'id':item.id}
        if item.status=='Published':notify(db,actor,'School announcement',item.title,item.route_id)
    elif n=='administrator.invite':
        require(actor,'schoolAdmin');clean(p,'name','email','phone');user,inv=new_user(db,actor,p,'schoolAdmin');result={'id':user.id,'invitation':inv}
    elif n=='administrator.primary':
        require(actor,'schoolAdmin');clean(p,'id')
        target=db.scalar(select(Membership).where(Membership.school_id==actor.school_id,Membership.user_id==text(p,'id'),Membership.role=='schoolAdmin',Membership.active==True))
        if not target or not db.get(User,target.user_id).contact_verified:fail(409,'Choose an active contact-verified school administrator.')
        for member in db.scalars(select(Membership).where(Membership.school_id==actor.school_id,Membership.role=='schoolAdmin')):member.primary=member.id==target.id
    elif n=='administrator.activate':
        require(actor,'schoolAdmin');clean(p,'id','active')
        member=db.scalar(select(Membership).where(Membership.school_id==actor.school_id,Membership.user_id==text(p,'id'),Membership.role=='schoolAdmin').with_for_update())
        if not member:fail(404,'Administrator not found.')
        value=bool(p.get('active'));user=db.get(User,member.user_id)
        if value and not user.contact_verified:fail(409,'The invited administrator must verify the contact first.')
        others=list(db.scalars(select(Membership).where(Membership.school_id==actor.school_id,Membership.role=='schoolAdmin',Membership.active==True,Membership.id!=member.id)))
        if not value and not others:fail(409,'Retain at least one active administrator.')
        member.active=value
        if not value and member.primary:member.primary=False;others[0].primary=True
        if not value:db.execute(update(LoginSession).where(LoginSession.membership_id==member.id).values(revoked=True))
    elif n=='school.onboardingComplete':
        require(actor,'schoolAdmin');clean(p)
        if not school.settings.get('address') or not school.settings.get('phone'):fail(409,'Complete the school address and phone first.')
        school.settings={**school.settings,'onboarded':True};school.status='Onboarding Complete'
    elif n=='school.preferences':
        require(actor,'schoolAdmin');clean(p,'language','units','reminderDays','channels')
        if p.get('language','English') not in {'English','Malayalam','Hindi'}:fail(422,'Unsupported language preference.')
        if p.get('units','km') not in {'km','Kilometres','Kilometers'}:fail(422,'Use kilometre units.')
        if 'reminderDays' in p and (not isinstance(p['reminderDays'],list) or any(type(v)!=int or v<1 or v>365 for v in p['reminderDays'])):fail(422,'Reminder days must be between 1 and 365.')
        school.settings={**school.settings,**p}
    elif n=='school.profile':
        require(actor,'schoolAdmin');clean(p,'name','address','phone','email','city')
        if 'name' in p:school.name=text(p,'name')
        school.settings={**school.settings,**{k:v for k,v in p.items() if k!='name'}}
    elif n=='school.documentPolicy':
        require(actor,'schoolAdmin');clean(p,'type','required','mandatoryDocumentTypes')
        required=list(p.get('mandatoryDocumentTypes',school.settings.get('mandatoryDocumentTypes',[])))
        if 'type' in p:
            if p.get('required') and p['type'] not in required:required.append(text(p,'type'))
            elif not p.get('required'):required=[t for t in required if t!=p['type']]
        if not required or any(not isinstance(t,str) or not t.strip() for t in required):fail(422,'Retain a non-empty document checklist.')
        school.settings={**school.settings,'mandatoryDocumentTypes':required}
        for v in db.scalars(select(Vehicle).where(Vehicle.school_id==school.id)):
            if vehicle_issues(db,school,v):v.approved=False;v.status='Restricted'
    elif n in {'notification.read','notification.readAll'}:
        clean(p,'id')
        visible={v['id'] for v in workspace(db,actor)['notifications']}
        ids=[text(p,'id')] if n.endswith('.read') else visible
        for id in ids:
            if id not in visible:fail(404,'Notification not found.')
            if not db.get(NotificationRead,(id,actor.user_id)):db.add(NotificationRead(notification_id=id,user_id=actor.user_id))
    elif n.startswith('school.'):
        require(actor,'superAdmin');clean(p,'id','name','city','contact','email','reason','active')
        target=db.get(School,p.get('id')) if p.get('id') else None
        if target and actor.demo_account and not target.is_demo:fail(404,'School not found.')
        if n=='school.invite':
            target=School(id=uid('SCH-'),name=text(p,'name'),is_demo=actor.demo_account,status='Invited',settings={'city':p.get('city',''),'contact':p.get('contact',''),'email':p.get('email',''),'mandatoryDocumentTypes':['Registration certificate','Insurance','Fitness certificate'],'onboarded':False})
            db.add(target);db.flush()
            scoped_actor=Actor(actor.user_id,'schoolAdmin',target.id,target.is_demo,actor.session_id,actor.demo_account)
            user,inv=new_user(db,scoped_actor,{'name':text(p,'contact'),'email':text(p,'email')},'schoolAdmin')
            result={'id':target.id,'invitation':inv}
        elif not target:fail(404,'School not found.')
        elif n=='school.onboarding':
            if not target.is_demo:fail(403,'Real school onboarding requires the invited administrator contact workflow.')
            target.settings={**target.settings,'onboarded':True};target.status='Onboarding Complete'
        elif n=='school.activate':
            if not target.settings.get('onboarded'):fail(409,'Complete school onboarding before activation.')
            target.status='Active'
        elif n=='school.suspend':
            text(p,'reason');target.status='Active' if p.get('active') else 'Suspended'
        else:fail(422,'Unknown school action.')
    else:fail(422,'Unknown or unsupported action.')
    school.revision+=1
    audit(db,actor,n,str(result.get('id',p.get('id',''))),json.dumps({k:v for k,v in p.items() if k not in {'password','token'}},default=str)[:10000])
    db.add(CommandReceipt(user_id=actor.user_id,key=body.idempotencyKey,body_hash=body_hash,result=result))
    try:db.commit()
    except IntegrityError:
        db.rollback();fail(409,'This contact, registration, admission or record already exists. Refresh before retrying.')
    return {'workspace':workspace(db,actor),'result':result,'revision':school.revision}
