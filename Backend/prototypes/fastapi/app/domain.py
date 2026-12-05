from datetime import date
from sqlalchemy import select, or_
from fastapi import HTTPException
from .models import *
from .security import Actor, fail, require, operational, user_view
from .config import settings

ACTIVE={'active','interrupted','completionPending'}
FINISHED={'completed','cancelled'}
MANAGERS={'schoolAdmin','fleetManager'}

def scoped(db, cls, id, actor):
    obj=db.get(cls,id)
    if not obj or obj.school_id!=actor.school_id:fail(404,'This record was not found in your school.')
    return obj

def audit(db, actor, action, record='', detail=''):
    db.add(Audit(school_id=actor.school_id,actor_id=actor.user_id,action=action,record_id=record,detail=detail))

def notify(db,actor,title,message,route_id=None):
    db.add(Notification(school_id=actor.school_id,title=title,message=message,route_id=route_id))

def approved_routes(db,actor):
    return set(db.scalars(select(Student.route_id).join(GuardianLink,GuardianLink.student_id==Student.id).where(GuardianLink.school_id==actor.school_id,GuardianLink.guardian_id==actor.user_id,GuardianLink.approved==True)))

def can_read_trip(db,actor,trip):
    if trip.school_id!=actor.school_id:return False
    if actor.role in MANAGERS or actor.role=='superAdmin':return True
    if actor.role=='driver':return trip.driver_id==actor.user_id
    if actor.role=='attendant':return trip.attendant_id==actor.user_id
    return actor.role=='parent' and trip.route_id in approved_routes(db,actor)

def require_trip(db,actor,id):
    trip=scoped(db,Trip,id,actor)
    if not can_read_trip(db,actor,trip):fail(404,'Trip not found.')
    return trip

def staff_eligible(db,school_id,user_id,role=None):
    profile=db.get(StaffProfile,(school_id,user_id));user=db.get(User,user_id)
    member=db.scalar(select(Membership).where(Membership.user_id==user_id,Membership.school_id==school_id,Membership.active==True,Membership.role==(role or (profile.role if profile else ''))))
    return bool(profile and user and member and user.active and user.contact_verified and profile.status=='Verified' and (not role or profile.role==role) and (profile.role!='driver' or (profile.licence and profile.licence_expiry and profile.licence_expiry>=now().date())))

def vehicle_issues(db,school,vehicle,check_crew=True):
    issues=[]
    docs=list(db.scalars(select(Document).where(Document.vehicle_id==vehicle.id,Document.school_id==school.id)))
    for name in school.settings.get('mandatoryDocumentTypes',['Registration certificate','Insurance','Fitness certificate']):
        if not any(d.name==name and d.status=='Verified' and d.expiry and d.expiry>=now().date() and d.content for d in docs):issues.append(f'{name} requires a valid, uploaded and independently verified document.')
    if not vehicle.data.get('photo'):issues.append('A vehicle identification photo is required.')
    for key in ['model','manufacturer','chassis','engine']:
        if not vehicle.data.get(key):issues.append(f'Complete the vehicle {key}.')
    for key,role in [('driverId','driver'),('attendantId','attendant')]:
        if check_crew and not staff_eligible(db,school.id,vehicle.data.get(key,''),role):issues.append(f'Assign a verified {role}.')
    return issues

def trip_issues(db,actor,trip, presence=False,ignore_id=None):
    school=db.get(School,actor.school_id);vehicle=scoped(db,Vehicle,trip.vehicle_id,actor);scoped(db,Route,trip.route_id,actor)
    errors=[]
    if not vehicle.approved or vehicle.status!='Operational':errors.append('Vehicle is not operationally approved.')
    errors+=vehicle_issues(db,school,vehicle,check_crew=False)
    if not staff_eligible(db,actor.school_id,trip.driver_id,'driver'):errors.append('Driver is unverified, suspended or has an expired licence.')
    if not staff_eligible(db,actor.school_id,trip.attendant_id,'attendant'):errors.append('Attendant is not eligible.')
    candidates=db.scalars(select(Trip).where(Trip.school_id==actor.school_id,Trip.id!=(ignore_id or trip.id),Trip.status.notin_(FINISHED)))
    for other in candidates:
        shared=other.vehicle_id==trip.vehicle_id or other.driver_id==trip.driver_id or other.attendant_id==trip.attendant_id
        if shared and ((trip.start_time<other.end_time and trip.end_time>other.start_time) or (trip.status in ACTIVE and other.status in ACTIVE)):
            errors.append(f'Vehicle or crew assignment overlaps {other.id}.')
    if presence and not (trip.driver_confirmed and trip.attendant_confirmed):errors.append('Both assigned staff must independently confirm presence.')
    return errors

def route_view(db,r):
    stops=db.scalars(select(RouteStop).where(RouteStop.route_id==r.id).order_by(RouteStop.position))
    return {'id':r.id,'code':r.code,'name':r.name,'distance':r.distance,'geometry':r.geometry,'stops':[{'id':s.id,'name':s.name,'time':s.time,'latitude':s.latitude,'longitude':s.longitude} for s in stops]}

def trip_view(t):
    return {'id':t.id,'routeId':t.route_id,'vehicleId':t.vehicle_id,'driverId':t.driver_id,'attendantId':t.attendant_id,'title':t.title,'startTime':t.start_time.isoformat(),'endTime':t.end_time.isoformat(),'status':t.status,'driverConfirmed':t.driver_confirmed,'attendantConfirmed':t.attendant_confirmed,'driverCompletion':t.driver_completed,'attendantCompletion':t.attendant_completed,'operationalStatus':t.operational_status,'delayMinutes':t.delay_minutes,'recurring':t.recurring,'notes':t.notes,'routeSnapshot':t.route_snapshot,'locationMode':t.location_mode,'replacementRequired':t.replacement_required,'interruptionReason':t.interruption_reason}

def workspace(db,actor):
    school=db.get(School,actor.school_id)
    def rows(cls):return list(db.scalars(select(cls).where(cls.school_id==actor.school_id)))
    privileged=actor.role in MANAGERS|{'superAdmin'}
    profile=db.get(StaffProfile,(actor.school_id,actor.user_id))
    restricted=actor.role in {'driver','attendant','fleetManager'} and (not profile or profile.status!='Verified')
    trips=[t for t in rows(Trip) if can_read_trip(db,actor,t)] if not restricted else []
    route_ids={t.route_id for t in trips}
    if actor.role=='parent':route_ids|=approved_routes(db,actor)
    vehicle_ids={t.vehicle_id for t in trips}
    if actor.role in {'driver','attendant'} and not restricted:
        vehicle_ids|={v.id for v in rows(Vehicle) if v.data.get('driverId' if actor.role=='driver' else 'attendantId')==actor.user_id}
    person_ids={actor.user_id}|{t.driver_id for t in trips}|{t.attendant_id for t in trips}
    staff=[]
    for p in rows(StaffProfile):
        if not privileged and p.user_id not in person_ids:continue
        if restricted and p.user_id!=actor.user_id:continue
        u=db.get(User,p.user_id);own=p.user_id==actor.user_id
        staff.append({'id':u.id,'name':u.name,'email':u.email if privileged or own else '', 'phone':u.phone if privileged or own else '', 'role':p.role,'status':p.status,'licence':p.licence if privileged or own else '', 'licenceExpiry':p.licence_expiry.isoformat() if p.licence_expiry and (privileged or own) else None,'identityDocument':p.identity_document if privileged or own else '', 'contactVerified':u.contact_verified,'vehicleIds':[v.id for v in rows(Vehicle) if v.data.get('driverId')==u.id or v.data.get('attendantId')==u.id]})
    vehicles=[v for v in rows(Vehicle) if (privileged or v.id in vehicle_ids) and not restricted]
    routes=[r for r in rows(Route) if (privileged or r.id in route_ids) and not restricted]
    children=[];guardians=[]
    links=rows(GuardianLink)
    for child in rows(Student):
        visible=actor.role=='schoolAdmin' or (actor.role=='parent' and any(l.student_id==child.id and l.guardian_id==actor.user_id and l.approved for l in links))
        if visible:children.append({'id':child.id,'name':child.name,'className':child.class_name,'admissionNumber':child.admission,'routeId':child.route_id,'stop':child.stop,'initials':''.join(s[0] for s in child.name.split()[:2]),'approved':True})
    if actor.role in {'schoolAdmin','parent'}:
        for m in rows(Membership):
            if m.role!='parent' or (actor.role=='parent' and m.user_id!=actor.user_id):continue
            u=db.get(User,m.user_id);ownlinks=[l for l in links if l.guardian_id==u.id]
            guardians.append({'id':u.id,'name':u.name,'email':u.email,'phone':u.phone or '', 'contactVerified':u.contact_verified,'childIds':[l.student_id for l in ownlinks],'approvedChildIds':[l.student_id for l in ownlinks if l.approved]})
    docs=[]
    if actor.role in MANAGERS or actor.role=='driver':
        for d in rows(Document):
            if d.vehicle_id and any(v.id==d.vehicle_id for v in vehicles):docs.append({'id':d.id,'vehicleId':d.vehicle_id,'name':d.name,'number':d.number,'expiry':d.expiry.isoformat() if d.expiry else None,'status':d.status,'version':d.version,'asset':'','downloadUrl':f'{settings.public_base_url}/api/v1/documents/{d.id}/file' if d.content else None})
    notices=[n for n in rows(Announcement) if actor.role=='schoolAdmin' or (n.status=='Published' and (actor.role!='parent' or n.route_id is None or n.route_id in route_ids))]
    notifications=[]
    for n in rows(Notification):
        if n.user_id and n.user_id!=actor.user_id:continue
        if actor.role=='parent' and n.route_id and n.route_id not in route_ids:continue
        notifications.append({'id':n.id,'title':n.title,'message':n.message,'time':n.time.isoformat(),'routeId':n.route_id,'read':db.get(NotificationRead,(n.id,actor.user_id)) is not None})
    audits=rows(Audit) if actor.role in {'schoolAdmin','superAdmin'} else []
    from .tracking import snapshot_tracking
    school_list=list(db.scalars(select(School).where(School.is_demo==True))) if actor.role=='superAdmin' and actor.demo_account else list(db.scalars(select(School))) if actor.role=='superAdmin' else [school]
    return {'currentUser':user_view(db,actor),'school':{'id':school.id,'name':school.name,'isDemo':school.is_demo,'timezone':school.timezone,'mandatoryDocumentTypes':school.settings.get('mandatoryDocumentTypes',[])},'revision':school.revision,'serverTime':now().isoformat(),
      'schools':[{'id':s.id,'name':s.name,'isDemo':s.is_demo,'status':s.status,**{k:v for k,v in s.settings.items() if k in {'city','address','phone','email','contact','onboarded'}}} for s in school_list],
      'administrators':[{'id':u.id,'name':u.name,'email':u.email,'active':m.active,'primary':m.primary,'contactVerified':u.contact_verified} for m in rows(Membership) if m.role=='schoolAdmin' for u in [db.get(User,m.user_id)]] if actor.role=='schoolAdmin' else [],
      'staff':staff,'guardians':guardians,'children':children,
      'vehicles':[{**v.data,'id':v.id,'registration':v.registration,'status':v.status,'approved':v.approved,'odometer':v.odometer} for v in vehicles],
      'documents':docs,'routes':[route_view(db,r) for r in routes],'trips':[trip_view(t) for t in trips],
      'incidents':[{'id':i.id,'tripId':i.trip_id,'type':i.type,'description':i.description,'reporter':db.get(User,i.reporter_id).name,'time':i.created_at.isoformat(),'resolved':i.resolved,'resolution':i.resolution} for i in rows(Incident) if actor.role!='parent' and (privileged or i.trip_id in {t.id for t in trips})],
      'announcements':[{'id':n.id,'title':n.title,'message':n.message,'audience':n.route_id or 'Whole school','routeId':n.route_id,'time':n.time.isoformat(),'status':n.status,'history':n.history} for n in notices],
      'maintenance':[{'id':m.id,'vehicleId':m.vehicle_id,'title':m.title,'date':m.date.isoformat(),'type':m.type,'description':m.description,'cost':float(m.cost),'complete':m.complete} for m in rows(Maintenance) if actor.role in MANAGERS or (actor.role=='driver' and m.vehicle_id in vehicle_ids)],
      'notifications':notifications,'audit':[{'action':a.action,'detail':a.detail,'time':a.time.isoformat(),'actor':db.get(User,a.actor_id).name if a.actor_id else 'System','recordId':a.record_id} for a in audits],
      'tracking':[snapshot_tracking(db,actor,t) for t in trips if t.status in ACTIVE],
      'config':{**school.settings,'locationUpdateSeconds':settings.location_update_seconds,'locationStaleSeconds':settings.location_stale_seconds,'mapStyleLightUrl':settings.public_base_url+'/api/v1/maps/style.json?theme=light','mapStyleDarkUrl':settings.public_base_url+'/api/v1/maps/style.json?theme=dark','geoapifyConfigured':bool(settings.geoapify_api_key),'persistent':True}}
