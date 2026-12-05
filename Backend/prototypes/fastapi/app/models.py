from datetime import datetime, timezone
from uuid import uuid4
from sqlalchemy import String, Text, Integer, Float, Boolean, DateTime, Date, ForeignKey, UniqueConstraint, CheckConstraint, LargeBinary, Numeric, Index
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column
from .db import Base

def uid(prefix=''):
    return prefix + str(uuid4())

def now():
    return datetime.now(timezone.utc)

class School(Base):
    __tablename__ = 'schools'
    id: Mapped[str] = mapped_column(String(80), primary_key=True)
    name: Mapped[str] = mapped_column(String(200))
    is_demo: Mapped[bool] = mapped_column(Boolean, default=False, index=True)
    status: Mapped[str] = mapped_column(String(30), default='Invited')
    timezone: Mapped[str] = mapped_column(String(50), default='Asia/Kolkata')
    settings: Mapped[dict] = mapped_column(JSONB, default=dict)
    revision: Mapped[int] = mapped_column(Integer, default=1)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)

class User(Base):
    __tablename__ = 'users'
    id: Mapped[str] = mapped_column(String(80), primary_key=True)
    name: Mapped[str] = mapped_column(String(160))
    email: Mapped[str] = mapped_column(String(254), unique=True, index=True)
    phone: Mapped[str | None] = mapped_column(String(25), unique=True, nullable=True)
    password_hash: Mapped[str | None] = mapped_column(Text, nullable=True)
    contact_verified: Mapped[bool] = mapped_column(Boolean, default=False)
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    demo_account: Mapped[bool] = mapped_column(Boolean, default=False)
    token_version: Mapped[int] = mapped_column(Integer, default=0)

class Membership(Base):
    __tablename__ = 'memberships'
    __table_args__ = (UniqueConstraint('user_id','school_id','role'),)
    id: Mapped[str] = mapped_column(String(80), primary_key=True, default=uid)
    user_id: Mapped[str] = mapped_column(ForeignKey('users.id'), index=True)
    school_id: Mapped[str] = mapped_column(ForeignKey('schools.id'), index=True)
    role: Mapped[str] = mapped_column(String(30))
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    primary: Mapped[bool] = mapped_column(Boolean, default=False)

class StaffProfile(Base):
    __tablename__ = 'staff_profiles'
    school_id: Mapped[str] = mapped_column(ForeignKey('schools.id'), primary_key=True)
    user_id: Mapped[str] = mapped_column(ForeignKey('users.id'), primary_key=True)
    role: Mapped[str] = mapped_column(String(30))
    status: Mapped[str] = mapped_column(String(30), default='Not Submitted')
    identity_document: Mapped[str] = mapped_column(Text, default='')
    licence: Mapped[str] = mapped_column(String(160), default='')
    licence_expiry: Mapped[datetime | None] = mapped_column(Date, nullable=True)
    reason: Mapped[str] = mapped_column(Text, default='')

class Vehicle(Base):
    __tablename__ = 'vehicles'
    __table_args__ = (UniqueConstraint('school_id','registration'), CheckConstraint('odometer >= 0'))
    id: Mapped[str] = mapped_column(String(80), primary_key=True)
    school_id: Mapped[str] = mapped_column(ForeignKey('schools.id'), index=True)
    registration: Mapped[str] = mapped_column(String(80))
    status: Mapped[str] = mapped_column(String(30), default='Draft')
    approved: Mapped[bool] = mapped_column(Boolean, default=False)
    odometer: Mapped[int] = mapped_column(Integer, default=0)
    data: Mapped[dict] = mapped_column(JSONB, default=dict)

class Document(Base):
    __tablename__ = 'documents'
    id: Mapped[str] = mapped_column(String(80), primary_key=True)
    school_id: Mapped[str] = mapped_column(ForeignKey('schools.id'), index=True)
    vehicle_id: Mapped[str | None] = mapped_column(ForeignKey('vehicles.id'), nullable=True, index=True)
    staff_id: Mapped[str | None] = mapped_column(ForeignKey('users.id'), nullable=True)
    name: Mapped[str] = mapped_column(String(100))
    number: Mapped[str] = mapped_column(String(160), default='')
    expiry: Mapped[datetime | None] = mapped_column(Date, nullable=True)
    status: Mapped[str] = mapped_column(String(30), default='Uploaded')
    version: Mapped[int] = mapped_column(Integer, default=1)
    file_name: Mapped[str] = mapped_column(String(200), default='')
    content_type: Mapped[str] = mapped_column(String(100), default='')
    content: Mapped[bytes | None] = mapped_column(LargeBinary, nullable=True)
    uploaded_by: Mapped[str] = mapped_column(ForeignKey('users.id'))
    reviewed_by: Mapped[str | None] = mapped_column(ForeignKey('users.id'), nullable=True)
    reason: Mapped[str] = mapped_column(Text, default='')
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)

class Route(Base):
    __tablename__ = 'routes'
    id: Mapped[str] = mapped_column(String(80), primary_key=True)
    school_id: Mapped[str] = mapped_column(ForeignKey('schools.id'), index=True)
    name: Mapped[str] = mapped_column(String(160))
    code: Mapped[str] = mapped_column(String(40))
    distance: Mapped[str] = mapped_column(String(80), default='')
    geometry: Mapped[dict | None] = mapped_column(JSONB, nullable=True)

class RouteStop(Base):
    __tablename__ = 'route_stops'
    __table_args__ = (UniqueConstraint('route_id','position'), CheckConstraint('latitude >= -90 AND latitude <= 90'), CheckConstraint('longitude >= -180 AND longitude <= 180'))
    id: Mapped[str] = mapped_column(String(80), primary_key=True, default=uid)
    route_id: Mapped[str] = mapped_column(ForeignKey('routes.id',ondelete='CASCADE'), index=True)
    position: Mapped[int] = mapped_column(Integer)
    name: Mapped[str] = mapped_column(String(160))
    time: Mapped[str] = mapped_column(String(5))
    latitude: Mapped[float] = mapped_column(Float)
    longitude: Mapped[float] = mapped_column(Float)

class Student(Base):
    __tablename__ = 'students'
    __table_args__ = (UniqueConstraint('school_id','admission'),)
    id: Mapped[str] = mapped_column(String(80), primary_key=True)
    school_id: Mapped[str] = mapped_column(ForeignKey('schools.id'), index=True)
    name: Mapped[str] = mapped_column(String(160))
    class_name: Mapped[str] = mapped_column(String(80))
    admission: Mapped[str] = mapped_column(String(100))
    route_id: Mapped[str] = mapped_column(ForeignKey('routes.id'))
    stop: Mapped[str] = mapped_column(String(160))

class GuardianLink(Base):
    __tablename__ = 'guardian_links'
    school_id: Mapped[str] = mapped_column(ForeignKey('schools.id'), primary_key=True)
    student_id: Mapped[str] = mapped_column(ForeignKey('students.id'), primary_key=True)
    guardian_id: Mapped[str] = mapped_column(ForeignKey('users.id'), primary_key=True)
    approved: Mapped[bool] = mapped_column(Boolean, default=False)

class Trip(Base):
    __tablename__ = 'trips'
    __table_args__ = (CheckConstraint('end_time > start_time'),)
    id: Mapped[str] = mapped_column(String(80), primary_key=True)
    school_id: Mapped[str] = mapped_column(ForeignKey('schools.id'), index=True)
    route_id: Mapped[str] = mapped_column(ForeignKey('routes.id'))
    vehicle_id: Mapped[str] = mapped_column(ForeignKey('vehicles.id'), index=True)
    driver_id: Mapped[str] = mapped_column(ForeignKey('users.id'), index=True)
    attendant_id: Mapped[str] = mapped_column(ForeignKey('users.id'), index=True)
    title: Mapped[str] = mapped_column(String(160))
    start_time: Mapped[datetime] = mapped_column(DateTime(timezone=True), index=True)
    end_time: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    status: Mapped[str] = mapped_column(String(30), default='scheduled')
    driver_confirmed: Mapped[bool] = mapped_column(Boolean, default=False)
    attendant_confirmed: Mapped[bool] = mapped_column(Boolean, default=False)
    driver_completed: Mapped[bool] = mapped_column(Boolean, default=False)
    attendant_completed: Mapped[bool] = mapped_column(Boolean, default=False)
    location_mode: Mapped[str] = mapped_column(String(20), default='gps')
    replacement_required: Mapped[bool] = mapped_column(Boolean, default=False)
    interruption_reason: Mapped[str] = mapped_column(Text, default='')
    operational_status: Mapped[str] = mapped_column(String(80), default='On schedule')
    delay_minutes: Mapped[int] = mapped_column(Integer, default=0)
    recurring: Mapped[bool] = mapped_column(Boolean, default=False)
    notes: Mapped[list] = mapped_column(JSONB, default=list)
    route_snapshot: Mapped[dict | None] = mapped_column(JSONB, nullable=True)

class Incident(Base):
    __tablename__ = 'incidents'
    id: Mapped[str] = mapped_column(String(80), primary_key=True)
    school_id: Mapped[str] = mapped_column(ForeignKey('schools.id'), index=True)
    trip_id: Mapped[str] = mapped_column(ForeignKey('trips.id'))
    type: Mapped[str] = mapped_column(String(80))
    description: Mapped[str] = mapped_column(Text)
    reporter_id: Mapped[str] = mapped_column(ForeignKey('users.id'))
    resolved: Mapped[bool] = mapped_column(Boolean, default=False)
    resolution: Mapped[str] = mapped_column(Text, default='')
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)

class Maintenance(Base):
    __tablename__ = 'maintenance'
    id: Mapped[str] = mapped_column(String(80), primary_key=True)
    school_id: Mapped[str] = mapped_column(ForeignKey('schools.id'), index=True)
    vehicle_id: Mapped[str] = mapped_column(ForeignKey('vehicles.id'))
    title: Mapped[str] = mapped_column(String(160))
    type: Mapped[str] = mapped_column(String(60))
    description: Mapped[str] = mapped_column(Text)
    cost: Mapped[float] = mapped_column(Numeric(12,2), default=0)
    complete: Mapped[bool] = mapped_column(Boolean, default=False)
    date: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)

class Announcement(Base):
    __tablename__ = 'announcements'
    id: Mapped[str] = mapped_column(String(80), primary_key=True)
    school_id: Mapped[str] = mapped_column(ForeignKey('schools.id'), index=True)
    route_id: Mapped[str | None] = mapped_column(ForeignKey('routes.id'), nullable=True)
    title: Mapped[str] = mapped_column(String(160))
    message: Mapped[str] = mapped_column(Text)
    status: Mapped[str] = mapped_column(String(30), default='Published')
    history: Mapped[list] = mapped_column(JSONB, default=list)
    time: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)

class Notification(Base):
    __tablename__ = 'notifications'
    id: Mapped[str] = mapped_column(String(80), primary_key=True, default=uid)
    school_id: Mapped[str] = mapped_column(ForeignKey('schools.id'), index=True)
    user_id: Mapped[str | None] = mapped_column(ForeignKey('users.id'), nullable=True, index=True)
    route_id: Mapped[str | None] = mapped_column(ForeignKey('routes.id'), nullable=True)
    title: Mapped[str] = mapped_column(String(160))
    message: Mapped[str] = mapped_column(Text)
    time: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)

class NotificationRead(Base):
    __tablename__ = 'notification_reads'
    notification_id: Mapped[str] = mapped_column(ForeignKey('notifications.id'), primary_key=True)
    user_id: Mapped[str] = mapped_column(ForeignKey('users.id'), primary_key=True)

class Audit(Base):
    __tablename__ = 'audit_events'
    id: Mapped[str] = mapped_column(String(80), primary_key=True, default=uid)
    school_id: Mapped[str] = mapped_column(ForeignKey('schools.id'), index=True)
    actor_id: Mapped[str | None] = mapped_column(ForeignKey('users.id'), nullable=True)
    action: Mapped[str] = mapped_column(String(160))
    record_id: Mapped[str] = mapped_column(String(100), default='')
    detail: Mapped[str] = mapped_column(Text, default='')
    time: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)

class LoginSession(Base):
    __tablename__ = 'login_sessions'
    id: Mapped[str] = mapped_column(String(80), primary_key=True, default=uid)
    user_id: Mapped[str] = mapped_column(ForeignKey('users.id'), index=True)
    membership_id: Mapped[str] = mapped_column(ForeignKey('memberships.id'))
    refresh_hash: Mapped[str] = mapped_column(String(64), unique=True)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    revoked: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)

class Challenge(Base):
    __tablename__ = 'auth_challenges'
    id: Mapped[str] = mapped_column(String(80), primary_key=True, default=uid)
    user_id: Mapped[str] = mapped_column(ForeignKey('users.id'))
    membership_id: Mapped[str | None] = mapped_column(ForeignKey('memberships.id'), nullable=True)
    purpose: Mapped[str] = mapped_column(String(100))
    code_hash: Mapped[str] = mapped_column(String(64))
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    attempts: Mapped[int] = mapped_column(Integer, default=0)
    consumed: Mapped[bool] = mapped_column(Boolean, default=False)

class Invitation(Base):
    __tablename__ = 'invitations'
    id: Mapped[str] = mapped_column(String(80), primary_key=True, default=uid)
    school_id: Mapped[str] = mapped_column(ForeignKey('schools.id'))
    user_id: Mapped[str] = mapped_column(ForeignKey('users.id'))
    token_hash: Mapped[str] = mapped_column(String(64), unique=True)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    accepted: Mapped[bool] = mapped_column(Boolean, default=False)
    created_by: Mapped[str] = mapped_column(ForeignKey('users.id'))

class LoginAttempt(Base):
    __tablename__ = 'login_attempts'
    key: Mapped[str] = mapped_column(String(64), primary_key=True)
    failures: Mapped[int] = mapped_column(Integer, default=0)
    locked_until: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)

class Outbox(Base):
    __tablename__ = 'mail_outbox'
    id: Mapped[str] = mapped_column(String(80), primary_key=True, default=uid)
    recipient: Mapped[str] = mapped_column(String(254))
    subject: Mapped[str] = mapped_column(String(200))
    body: Mapped[str] = mapped_column(Text)
    delivered: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)

class CommandReceipt(Base):
    __tablename__ = 'command_receipts'
    user_id: Mapped[str] = mapped_column(ForeignKey('users.id'), primary_key=True)
    key: Mapped[str] = mapped_column(String(100), primary_key=True)
    body_hash: Mapped[str] = mapped_column(String(64))
    result: Mapped[dict] = mapped_column(JSONB)
    time: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)
