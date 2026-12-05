from dataclasses import dataclass
from datetime import timedelta
import hashlib, hmac, secrets
import jwt
from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError, VerificationError
from fastapi import Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select
from sqlalchemy.orm import Session
from .config import settings
from .db import get_session
from .models import User, Membership, School, LoginSession, StaffProfile, now

passwords = PasswordHasher()
DUMMY_HASH = passwords.hash(secrets.token_urlsafe(32))
bearer = HTTPBearer(auto_error=False)
STAFF = {'driver','attendant','fleetManager'}
MFA = {'superAdmin','schoolAdmin','fleetManager'}

def fail(status, message):
    raise HTTPException(status, detail=message)

def digest(value):
    return hmac.new(settings.jwt_secret.encode(), value.encode(), hashlib.sha256).hexdigest()

def email_key(value):
    return value.strip().casefold()

def phone_key(value):
    digits = ''.join(c for c in value if c.isdigit())
    if len(digits)==14 and digits.startswith('0091'):return digits[4:]
    if len(digits)==12 and digits.startswith('91'):return digits[2:]
    return digits

def password_ok(value):
    return len(value)>=8 and any(c.isdigit() for c in value) and any(not c.isalnum() for c in value)

def verify_password(value, encoded):
    try:return passwords.verify(encoded or DUMMY_HASH, value) and encoded is not None
    except (VerifyMismatchError, VerificationError):return False

@dataclass(frozen=True)
class Actor:
    user_id: str
    role: str
    school_id: str
    is_demo: bool
    session_id: str
    demo_account: bool = False

def get_actor(auth: HTTPAuthorizationCredentials | None = Depends(bearer), db: Session=Depends(get_session)):
    if not auth:fail(401,'Sign in to continue.')
    try:
        claims=jwt.decode(auth.credentials,settings.jwt_secret,algorithms=['HS256'],audience='sarathy',options={'require':['exp','iat','sub','sid','mid','ver','type']})
        if claims['type']!='access':raise ValueError()
        session=db.get(LoginSession,claims['sid']);user=db.get(User,claims['sub']);member=db.get(Membership,claims['mid'])
        if not session or session.revoked or session.expires_at<=now() or session.user_id!=user.id or session.membership_id!=member.id:raise ValueError()
        if not user.active or not user.contact_verified or not member.active or member.user_id!=user.id or user.token_version!=claims['ver']:raise ValueError()
        school=db.get(School,member.school_id)
        if not school or (user.demo_account and (not school.is_demo or not settings.demo_enabled)):raise ValueError()
        return Actor(user.id,member.role,member.school_id,school.is_demo,session.id,user.demo_account)
    except (jwt.PyJWTError, ValueError, AttributeError, TypeError):
        fail(401,'Your session expired or was revoked. Sign in again.')

def require(actor, *roles):
    if actor.role not in roles:fail(403,'Your account cannot perform this action.')

def operational(db, actor):
    school=db.get(School,actor.school_id)
    if school.status!='Active':fail(403,'This school is not active for operations.')
    if actor.role in STAFF:
        profile=db.get(StaffProfile,(actor.school_id,actor.user_id))
        if not profile or profile.status!='Verified':fail(403,'Independent school verification is required before operations.')

def user_view(db, actor):
    user=db.get(User,actor.user_id);school=db.get(School,actor.school_id)
    return {'id':user.id,'name':user.name,'email':user.email,'phone':user.phone or '', 'role':actor.role,'schoolId':school.id,'schoolName':school.name,'isDemo':school.is_demo,'contactVerified':user.contact_verified}

def issue_session(db,user,member,response, existing=None):
    refresh=secrets.token_urlsafe(48)
    session=existing or LoginSession(user_id=user.id,membership_id=member.id,refresh_hash=digest(refresh),expires_at=now()+timedelta(days=settings.refresh_days))
    session.refresh_hash=digest(refresh);session.expires_at=now()+timedelta(days=settings.refresh_days)
    db.add(session);db.flush()
    school=db.get(School,member.school_id)
    actor=Actor(user.id,member.role,school.id,school.is_demo,session.id,user.demo_account)
    token=jwt.encode({'sub':user.id,'sid':session.id,'mid':member.id,'ver':user.token_version,'type':'access','aud':'sarathy','iat':now(),'exp':now()+timedelta(seconds=settings.access_seconds)},settings.jwt_secret,algorithm='HS256')
    response.set_cookie('sarathy_refresh',refresh,httponly=True,secure=settings.environment=='production',samesite='lax',max_age=settings.refresh_days*86400,path='/api/v1/auth')
    return {'accessToken':token,'refreshToken':refresh,'expiresIn':settings.access_seconds,'user':user_view(db,actor)}
