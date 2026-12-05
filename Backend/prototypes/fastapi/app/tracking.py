"""Driver-device telemetry. Captured timestamps, not upload order, drive freshness."""
from datetime import datetime, timedelta
import hashlib, json, math
from uuid import UUID
from fastapi import APIRouter, Depends
from pydantic import BaseModel, ConfigDict, Field, AwareDatetime
from sqlalchemy import select, UniqueConstraint, Float, ForeignKey, String, DateTime, Integer, Boolean
from sqlalchemy.orm import Mapped, mapped_column, Session
from .db import Base, get_session
from .models import Trip, Route, School, now, uid
from .domain import require_trip, scoped, ACTIVE, FINISHED, route_view, audit
from .security import Actor, get_actor, require, operational, fail
from .config import settings

class CrewPresence(Base):
    __tablename__='crew_presence'
    school_id: Mapped[str]=mapped_column(ForeignKey('schools.id'),primary_key=True)
    user_id: Mapped[str]=mapped_column(ForeignKey('users.id'),primary_key=True)
    last_seen: Mapped[datetime]=mapped_column(DateTime(timezone=True),default=now)

class TrackingSession(Base):
    __tablename__='tracking_sessions'
    id: Mapped[str]=mapped_column(String(80),primary_key=True,default=uid)
    trip_id: Mapped[str]=mapped_column(ForeignKey('trips.id'),index=True)
    user_id: Mapped[str]=mapped_column(ForeignKey('users.id'))
    login_id: Mapped[str]=mapped_column(ForeignKey('login_sessions.id'))
    device_hash: Mapped[str]=mapped_column(String(64))
    source: Mapped[str]=mapped_column(String(20))
    active: Mapped[bool]=mapped_column(Boolean,default=True)
    created_at: Mapped[datetime]=mapped_column(DateTime(timezone=True),default=now)

class LocationSample(Base):
    __tablename__='location_samples'
    __table_args__=(UniqueConstraint('trip_id','sample_id'),UniqueConstraint('tracking_session_id','sequence'))
    id: Mapped[str]=mapped_column(String(80),primary_key=True,default=uid)
    trip_id: Mapped[str]=mapped_column(ForeignKey('trips.id'),index=True)
    sample_id: Mapped[str]=mapped_column(String(80))
    tracking_session_id: Mapped[str]=mapped_column(ForeignKey('tracking_sessions.id'))
    sequence: Mapped[int]=mapped_column(Integer)
    latitude: Mapped[float]=mapped_column(Float)
    longitude: Mapped[float]=mapped_column(Float)
    accuracy: Mapped[float]=mapped_column(Float)
    speed: Mapped[float|None]=mapped_column(Float,nullable=True)
    heading: Mapped[float|None]=mapped_column(Float,nullable=True)
    source: Mapped[str]=mapped_column(String(20))
    captured_at: Mapped[datetime]=mapped_column(DateTime(timezone=True),index=True)
    received_at: Mapped[datetime]=mapped_column(DateTime(timezone=True),default=now)
    fingerprint: Mapped[str]=mapped_column(String(64))

router=APIRouter(tags=['driver telemetry'])
class Strict(BaseModel):model_config=ConfigDict(extra='forbid',allow_inf_nan=False)
class Start(Strict):
    deviceId:str=Field(min_length=8,max_length=200)
    source:str='gps'
class Sample(Strict):
    sampleId:str=Field(min_length=8,max_length=80)
    sequence:int=Field(ge=0,le=2147483647)
    capturedAt:AwareDatetime
    latitude:float=Field(ge=-90,le=90)
    longitude:float=Field(ge=-180,le=180)
    accuracy:float=Field(gt=0,le=100000)
    speed:float|None=Field(default=None,ge=0)
    heading:float|None=Field(default=None,ge=0,le=360)
    source:str='gps'
class Batch(Strict):
    trackingSessionId:str=Field(max_length=80)
    samples:list[Sample]=Field(min_length=1,max_length=100)

def heartbeat(db,actor):
    row=db.get(CrewPresence,(actor.school_id,actor.user_id))
    if not row:row=CrewPresence(school_id=actor.school_id,user_id=actor.user_id)
    row.last_seen=now();db.add(row)

def both_online(db,trip):
    threshold=now()-timedelta(seconds=60)
    return all((p:=db.get(CrewPresence,(trip.school_id,id))) and p.last_seen>=threshold for id in [trip.driver_id,trip.attendant_id])

def distance(a,b):
    p1,p2=math.radians(a.latitude),math.radians(b.latitude)
    dl=math.radians(b.longitude-a.longitude);dp=p2-p1
    h=math.sin(dp/2)**2+math.cos(p1)*math.cos(p2)*math.sin(dl/2)**2
    return 6371000*2*math.asin(min(1,math.sqrt(h)))

def sample_view(s):
    if not s:return None
    return {'sampleId':s.sample_id,'sequence':s.sequence,'latitude':s.latitude,'longitude':s.longitude,'accuracy':s.accuracy,'speed':s.speed,'heading':s.heading,'source':s.source,'capturedAt':s.captured_at.isoformat(),'receivedAt':s.received_at.isoformat()}

def latest(db,trip):
    return db.scalar(select(LocationSample).where(LocationSample.trip_id==trip.id).order_by(LocationSample.captured_at.desc(),LocationSample.received_at.desc()).limit(1))

def snapshot_tracking(db,actor,trip):
    s=latest(db,trip);age=max(0,(now()-s.captured_at).total_seconds()) if s else None
    stale=not s or age>settings.location_stale_seconds
    connection='completed' if trip.status in FINISHED else 'unavailable' if not s else 'stale' if stale else 'live'
    route=trip.route_snapshot or route_view(db,db.get(Route,trip.route_id))
    return {'tripId':trip.id,'status':trip.status,'source':s.source if s else trip.location_mode,'stale':stale,'connection':connection,'ageSeconds':round(age) if age is not None else None,'routeGeometry':route.get('geometry'),'stops':route['stops'],'eta':None,**(sample_view(s) or {})}

@router.post('/trips/{id}/tracking-session')
def start(id:str,body:Start,actor:Actor=Depends(get_actor),db:Session=Depends(get_session)):
    require(actor,'driver');operational(db,actor)
    t=scoped(db,Trip,id,actor)
    # Lock the trip for single-device handover, competing uploads and completion.
    db.refresh(t,with_for_update=True)
    if t.driver_id!=actor.user_id:fail(403,'Only the assigned driver can share this bus location.')
    if t.status not in ACTIVE:fail(409,'Start the trip before sharing GPS.')
    if body.source not in {'gps','demo'} or (body.source=='demo' and not actor.is_demo):fail(403,'Simulation is available only in the permanent demo school.')
    device_hash=hashlib.sha256(body.deviceId.encode()).hexdigest()
    sessions=list(db.scalars(select(TrackingSession).where(TrackingSession.trip_id==t.id,TrackingSession.active==True)))
    session=next((s for s in sessions if s.login_id==actor.session_id and s.device_hash==device_hash and s.source==body.source),None)
    if not session:
        for s in sessions:s.active=False
        session=TrackingSession(trip_id=t.id,user_id=actor.user_id,login_id=actor.session_id,device_hash=device_hash,source=body.source)
        db.add(session);audit(db,actor,'Tracking device authorised',t.id,body.source)
    t.location_mode=body.source;heartbeat(db,actor);db.commit()
    return {'trackingSessionId':session.id,'updateSeconds':settings.location_update_seconds,'staleSeconds':settings.location_stale_seconds,'source':body.source}

@router.post('/trips/{id}/locations')
def upload(id:str,body:Batch,actor:Actor=Depends(get_actor),db:Session=Depends(get_session)):
    require(actor,'driver');operational(db,actor)
    t=scoped(db,Trip,id,actor);db.refresh(t,with_for_update=True)
    if t.driver_id!=actor.user_id:fail(403,'Only the assigned driver can publish locations.')
    if t.status not in ACTIVE:fail(409,'Tracking has ended for this trip. No more samples are accepted.')
    session=db.get(TrackingSession,body.trackingSessionId)
    if not session or not session.active or session.trip_id!=id or session.user_id!=actor.user_id or session.login_id!=actor.session_id:fail(403,'This tracking device session is inactive. Start a new authorised session.')
    result={'accepted':[],'duplicates':[],'rejected':[]}
    for s in sorted(body.samples,key=lambda x:x.capturedAt):
        fingerprint=hashlib.sha256(s.model_dump_json().encode()).hexdigest()
        previous=db.scalar(select(LocationSample).where(LocationSample.trip_id==id,LocationSample.sample_id==s.sampleId))
        if previous:
            if previous.fingerprint==fingerprint:result['duplicates'].append(s.sampleId)
            else:result['rejected'].append({'sampleId':s.sampleId,'reason':'Sample ID was already used for different data.'})
            continue
        reason=None
        if s.source!=session.source:reason='The source does not match the authorised session.'
        elif s.capturedAt>now()+timedelta(seconds=30):reason='Capture time is in the future.'
        elif s.capturedAt<session.created_at-timedelta(seconds=30):reason='Capture time predates this tracking session.'
        elif s.accuracy>settings.location_max_accuracy:reason='GPS accuracy is insufficient.'
        elif s.speed is not None and s.speed>settings.location_max_speed:reason='GPS speed is implausible.'
        elif db.scalar(select(LocationSample).where(LocationSample.tracking_session_id==session.id,LocationSample.sequence==s.sequence)):reason='This sequence was already used.'
        # Validate both neighbours. A late offline batch cannot insert an impossible jump.
        neighbours=[db.scalar(select(LocationSample).where(LocationSample.trip_id==id,LocationSample.captured_at< s.capturedAt).order_by(LocationSample.captured_at.desc()).limit(1)),db.scalar(select(LocationSample).where(LocationSample.trip_id==id,LocationSample.captured_at>=s.capturedAt).order_by(LocationSample.captured_at).limit(1))]
        for neighbour in neighbours:
            if reason or not neighbour:continue
            seconds=abs((s.capturedAt-neighbour.captured_at).total_seconds())
            metres=distance(s,neighbour)-s.accuracy-neighbour.accuracy
            if metres>max(20,seconds*settings.location_max_speed):reason='Movement between GPS samples is implausible.'
        if reason:result['rejected'].append({'sampleId':s.sampleId,'reason':reason});continue
        row=LocationSample(trip_id=id,sample_id=s.sampleId,tracking_session_id=session.id,sequence=s.sequence,latitude=s.latitude,longitude=s.longitude,accuracy=s.accuracy,speed=s.speed,heading=s.heading,source=s.source,captured_at=s.capturedAt,fingerprint=fingerprint)
        db.add(row);db.flush();result['accepted'].append(s.sampleId)
    heartbeat(db,actor);db.commit()
    result['lastSample']=sample_view(latest(db,t));result['tracking']=snapshot_tracking(db,actor,t)
    return result

@router.get('/trips/{id}/tracking')
def tracking(id:str,actor:Actor=Depends(get_actor),db:Session=Depends(get_session)):
    t=require_trip(db,actor,id);return snapshot_tracking(db,actor,t)

@router.get('/trips/{id}/history')
def history(id:str,actor:Actor=Depends(get_actor),db:Session=Depends(get_session)):
    t=require_trip(db,actor,id)
    # Parents need last-known bus location; precise historical travel is staff-only.
    require(actor,'schoolAdmin','fleetManager','driver','superAdmin')
    samples=db.scalars(select(LocationSample).where(LocationSample.trip_id==id).order_by(LocationSample.captured_at.desc()).limit(2000))
    return {'tripId':id,'samples':list(reversed([sample_view(s) for s in samples]))}
