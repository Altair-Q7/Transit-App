from datetime import timedelta
import secrets
from fastapi import APIRouter, Depends, Request, Response
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import select, or_, update, case
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session
from .db import get_session
from .config import settings
from .models import User, Membership, School, LoginSession, Challenge, Invitation, LoginAttempt, Outbox, Audit, now, uid
from .security import *

router=APIRouter(prefix='/auth',tags=['authentication'])
class Strict(BaseModel):model_config=ConfigDict(extra='forbid')
class Login(Strict):
    contact:str=Field(min_length=3,max_length=254)
    password:str=Field(min_length=1,max_length=256)
    schoolId:str|None=Field(default=None,max_length=80)
class Verify(Strict):
    challengeId:str=Field(min_length=1,max_length=80)
    code:str=Field(pattern=r'^\d{6}$')
class Refresh(Strict):refreshToken:str|None=Field(default=None,max_length=256)
class ChangePassword(Strict):
    oldPassword:str=Field(min_length=1,max_length=256)
    newPassword:str=Field(min_length=8,max_length=256)
class InviteVerify(Strict):
    token:str=Field(min_length=1,max_length=256)
    contact:str=Field(min_length=3,max_length=254)
class InviteAccept(InviteVerify):
    challengeId:str=Field(min_length=1,max_length=80)
    code:str=Field(pattern=r'^\d{6}$')
    password:str=Field(min_length=8,max_length=256)
class Recover(Strict):contact:str=Field(min_length=3,max_length=254)
class Reset(Strict):
    challengeId:str=Field(min_length=1,max_length=80)
    code:str=Field(pattern=r'^\d{6}$')
    password:str=Field(min_length=8,max_length=256)

def find_user(db,contact):
    return db.scalar(select(User).where(User.email==email_key(contact))) if '@' in contact else db.scalar(select(User).where(User.phone==phone_key(contact)))

def contact_key(value):
    return email_key(value) if '@' in value else phone_key(value)

def remote_key(request):
    # Forwarded headers are untrusted here. The trusted proxy owns request.client.
    return request.client.host if request.client else 'unknown'

def throttle(db,purpose,identity,limit,seconds):
    """A persisted, atomic fixed window; failed requests cannot roll it back."""
    stamp=now();reset=stamp+timedelta(seconds=seconds)
    key=digest('rate:v2|'+purpose+'|'+identity)
    expired=(LoginAttempt.locked_until.is_(None)) | (LoginAttempt.locked_until<=stamp)
    stmt=insert(LoginAttempt).values(key=key,failures=1,locked_until=reset)
    stmt=stmt.on_conflict_do_update(index_elements=[LoginAttempt.key],set_={
        'failures':case((expired,1),else_=LoginAttempt.failures+1),
        'locked_until':case((expired,reset),else_=LoginAttempt.locked_until),
    }).returning(LoginAttempt.failures)
    count=db.scalar(stmt)
    db.commit()
    if count>limit:fail(429,'Too many requests. Wait before trying again.')

def issuance_limits(db,request,purpose,contact):
    throttle(db,'issue:'+purpose+':ip',remote_key(request),50,900)
    throttle(db,'issue:'+purpose+':contact',contact_key(contact),5,900)

def demo_challenge(db,user,member):
    school=db.get(School,member.school_id) if member else None
    return bool(user and user.demo_account and school and school.is_demo and settings.demo_enabled)

def delivery_ready(db,user=None,member=None):
    if not demo_challenge(db,user,member) and not settings.smtp_host.strip():
        fail(503,'Secure code delivery is unavailable. An administrator must configure email delivery before this workflow can continue.')

def valid_identity(db,user,member,contact=True):
    if user:db.refresh(user)
    if member:db.refresh(member)
    if not user or not member or member.user_id!=user.id or not user.active or not member.active or (contact and not user.contact_verified):
        fail(403,'Account or school membership is inactive.')
    school=db.get(School,member.school_id)
    if not school or (user.demo_account and (not school.is_demo or not settings.demo_enabled)):
        fail(403,'This account cannot access this school.')
    return school

def challenge(db,user,member,purpose):
    delivery_ready(db,user,member)
    demo=demo_challenge(db,user,member)
    code='246810' if demo else f'{secrets.randbelow(1000000):06d}'
    # Only the latest code for this account, membership and purpose remains valid.
    db.execute(update(Challenge).where(Challenge.user_id==user.id,Challenge.membership_id==(member.id if member else None),Challenge.purpose==purpose,Challenge.consumed==False).values(consumed=True))
    ch=Challenge(user_id=user.id,membership_id=member.id if member else None,purpose=purpose,code_hash=digest(code),expires_at=now()+timedelta(minutes=5))
    db.add(ch);db.flush()
    if not demo:
        db.add(Outbox(recipient=user.email,subject='Sarathy verification code',body=f'Your Sarathy verification code is {code}. It expires in five minutes.'))
    result={'mfaRequired':True,'challengeId':ch.id,'expiresIn':300}
    if demo:result['demoCode']=code
    return result

def consume(db,id,code,purpose,request,expected_user_id=None,expected_membership_id=None):
    peek=db.get(Challenge,id)
    family=purpose.split(':',1)[0]
    throttle(db,'verify:'+family+':ip',remote_key(request),60,900)
    if peek:throttle(db,'verify:'+family+':account',peek.user_id,10,900)
    ch=db.scalar(select(Challenge).where(Challenge.id==id).with_for_update().execution_options(populate_existing=True))
    if not ch or ch.consumed or ch.expires_at<=now() or ch.attempts>=5 or ch.purpose!=purpose or (expected_user_id is not None and ch.user_id!=expected_user_id) or (expected_membership_id is not None and ch.membership_id!=expected_membership_id):
        fail(400,'The verification code is invalid or expired.')
    ch.attempts+=1
    if not isinstance(code,str) or not hmac.compare_digest(ch.code_hash,digest(code)):
        db.commit();fail(400,'The verification code is invalid or expired.')
    ch.consumed=True
    return ch

@router.post('/login')
def login(body:Login,request:Request,response:Response,db:Session=Depends(get_session)):
    throttle(db,'login:ip',remote_key(request),100,900)
    throttle(db,'login:contact',contact_key(body.contact),20,900)
    user=find_user(db,body.contact)
    checked_hash=user.password_hash if user else None
    valid=verify_password(body.password,checked_hash)
    if not user or not valid or not user.active or not user.contact_verified:
        throttle(db,'login:failed-contact',contact_key(body.contact),5,900)
        fail(401,'Check your account details and try again.')
    if user.demo_account and not settings.demo_enabled:fail(403,'Demo sign-in is disabled.')
    members=list(db.scalars(select(Membership).where(Membership.user_id==user.id,Membership.active==True)))
    if body.schoolId:members=[m for m in members if m.school_id==body.schoolId]
    if not members:fail(403,'This school membership is inactive or pending activation.')
    if len(members)>1:fail(409,'Enter the School ID for the membership you want to use.')
    member=members[0];school=valid_identity(db,user,member)
    if user.password_hash!=checked_hash:fail(401,'Account credentials changed. Sign in again.')
    if member.role in MFA:issuance_limits(db,request,'mfa',body.contact)
    db.add(Audit(school_id=school.id,actor_id=user.id,action='Password login accepted',record_id=user.id,detail='MFA pending' if member.role in MFA else 'Password verified'))
    result=challenge(db,user,member,'mfa') if member.role in MFA else issue_session(db,user,member,response)
    db.commit();return result

@router.post('/verify')
def verify(body:Verify,request:Request,response:Response,db:Session=Depends(get_session)):
    ch=consume(db,body.challengeId,body.code,'mfa',request);user=db.get(User,ch.user_id);member=db.get(Membership,ch.membership_id)
    valid_identity(db,user,member)
    if member.role not in MFA:fail(400,'This account does not require this verification workflow.')
    result=issue_session(db,user,member,response)
    db.add(Audit(school_id=member.school_id,actor_id=user.id,action='MFA login completed',record_id=user.id))
    db.commit();return result

@router.post('/refresh')
def refresh(body:Refresh,request:Request,response:Response,db:Session=Depends(get_session)):
    token=body.refreshToken or request.cookies.get('sarathy_refresh','')
    session=db.scalar(select(LoginSession).where(LoginSession.refresh_hash==digest(token)).with_for_update())
    if not token or not session or session.revoked or session.expires_at<=now():fail(401,'Session expired. Sign in again.')
    user=db.get(User,session.user_id);member=db.get(Membership,session.membership_id)
    valid_identity(db,user,member)
    result=issue_session(db,user,member,response,session);db.commit();return result

@router.post('/logout')
def logout(body:Refresh,response:Response,actor:Actor=Depends(get_actor),db:Session=Depends(get_session)):
    session=db.get(LoginSession,actor.session_id);session.revoked=True
    db.commit();response.delete_cookie('sarathy_refresh',path='/api/v1/auth');return {'ok':True}

@router.post('/password')
def password(body:ChangePassword,actor:Actor=Depends(get_actor),db:Session=Depends(get_session)):
    user=db.get(User,actor.user_id)
    if not verify_password(body.oldPassword,user.password_hash):fail(400,'Current password is incorrect.')
    if not password_ok(body.newPassword):fail(422,'Use at least eight characters, a number and a special character.')
    user.password_hash=passwords.hash(body.newPassword)
    db.execute(update(Challenge).where(Challenge.user_id==user.id).values(consumed=True))
    db.execute(update(LoginSession).where(LoginSession.user_id==user.id,LoginSession.id!=actor.session_id).values(revoked=True))
    db.add(Audit(school_id=actor.school_id,actor_id=user.id,action='Password changed',record_id=user.id))
    db.commit();return {'ok':True}

@router.post('/invitations/verify')
def invite_verify(body:InviteVerify,request:Request,db:Session=Depends(get_session)):
    issuance_limits(db,request,'invitation',body.contact)
    invitation=db.scalar(select(Invitation).where(Invitation.token_hash==digest(body.token)))
    user=find_user(db,body.contact)
    if not invitation or invitation.accepted or invitation.expires_at<=now() or not user or invitation.user_id!=user.id:fail(400,'Invitation and contact do not match, or the invitation expired.')
    member=db.scalar(select(Membership).where(Membership.user_id==user.id,Membership.school_id==invitation.school_id))
    if not user.active or not member or (user.demo_account and not db.get(School,member.school_id).is_demo):fail(400,'Invitation is unavailable.')
    result=challenge(db,user,member,'invite:'+invitation.id);db.commit()
    result.update({'accountId':user.id,'role':member.role,'email':user.email,'schoolId':member.school_id})
    return result

@router.post('/invitations/accept')
def invite_accept(body:InviteAccept,request:Request,db:Session=Depends(get_session)):
    throttle(db,'accept:ip',remote_key(request),60,900)
    invitation=db.scalar(select(Invitation).where(Invitation.token_hash==digest(body.token)))
    user=find_user(db,body.contact)
    if not invitation or invitation.accepted or invitation.expires_at<=now() or not user or user.id!=invitation.user_id:fail(400,'Invitation is invalid, expired or already used.')
    if not password_ok(body.password):fail(422,'Use eight characters, a number and a special character.')
    member=db.scalar(select(Membership).where(Membership.user_id==user.id,Membership.school_id==invitation.school_id))
    if not user.active or not member:fail(400,'Invitation is unavailable.')
    consume(db,body.challengeId,body.code,'invite:'+invitation.id,request,user.id,member.id)
    invitation=db.scalar(select(Invitation).where(Invitation.id==invitation.id).with_for_update().execution_options(populate_existing=True))
    if invitation.accepted or invitation.expires_at<=now():fail(400,'Invitation is invalid, expired or already used.')
    if user.demo_account and (not settings.demo_enabled or not db.get(School,member.school_id).is_demo):fail(403,'Demo sign-in is disabled.')
    db.execute(update(Challenge).where(Challenge.user_id==user.id).values(consumed=True))
    user.password_hash=passwords.hash(body.password);user.contact_verified=True;invitation.accepted=True
    school=db.scalar(select(School).where(School.id==invitation.school_id).with_for_update())
    if member.role=='schoolAdmin' and member.primary and not member.active and school.status in {'Invited','Onboarding','Onboarding Complete'}:
        another=db.scalar(select(Membership).where(Membership.school_id==school.id,Membership.role=='schoolAdmin',Membership.active==True,Membership.id!=member.id))
        if not another:
            member.active=True
            db.add(Audit(school_id=school.id,actor_id=user.id,action='Initial administrator activated',record_id=user.id,detail='Invited primary contact verified; school operational activation remains separate.'))
    db.add(Audit(school_id=invitation.school_id,actor_id=user.id,action='Invitation accepted',record_id=user.id,detail='Contact verified; document review, administrator activation and guardian approval remain separate.'))
    db.commit();return {'ok':True,'message':'Contact verified. Continue with personal documents and school approval.'}

@router.post('/recovery/request')
def recovery(body:Recover,request:Request,db:Session=Depends(get_session)):
    issuance_limits(db,request,'recovery',body.contact)
    user=find_user(db,body.contact)
    member=db.scalar(select(Membership).where(Membership.user_id==user.id,Membership.active==True)) if user else None
    # Fail uniformly for unknown and real contacts if delivery is not configured.
    delivery_ready(db,user,member)
    result={'challengeId':uid(),'message':'If this account exists, a recovery code has been prepared.'}
    if user and user.active and user.contact_verified and member:
        issued=challenge(db,user,member,'recovery');result['challengeId']=issued['challengeId']
    db.commit();return result

@router.post('/recovery/confirm')
def reset(body:Reset,request:Request,db:Session=Depends(get_session)):
    if not password_ok(body.password):fail(422,'Use eight characters, a number and a special character.')
    ch=consume(db,body.challengeId,body.code,'recovery',request);user=db.get(User,ch.user_id);member=db.get(Membership,ch.membership_id)
    valid_identity(db,user,member)
    db.execute(update(Challenge).where(Challenge.user_id==user.id).values(consumed=True))
    user.password_hash=passwords.hash(body.password);user.token_version+=1
    db.execute(update(LoginSession).where(LoginSession.user_id==user.id).values(revoked=True))
    db.commit();return {'ok':True}
