from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.api.deps import get_current_crew, get_current_operator
from app.core.security import hash_password
from app.db.session import get_db
from app.models.fleet import Bus, Route
from app.models.operator import Crew, Operator
from app.models.trip import Trip, TripStatus
from app.schemas.schemas import CrewCreate, CrewUpdate
from app.services.transit import route_view, trip_view
from app.api.v1.endpoints.fleet import commit_unique

router = APIRouter(prefix='/crew', tags=['crew'])


@router.get('/assignments')
def assignments(crew: Crew = Depends(get_current_crew), db: Session = Depends(get_db)):
    active = db.query(Trip).filter_by(crew_id=crew.id, status=TripStatus.ACTIVE).first()
    return {'crew_id': crew.id, 'crew_name': crew.name,
            'buses': [{'id': b.id, 'registration_number': b.registration_number, 'capacity': b.capacity, 'active': b.active}
                      for b in db.query(Bus).filter_by(operator_id=crew.operator_id, active=True).all()],
            'routes': [route_view(r) for r in db.query(Route).filter_by(operator_id=crew.operator_id).all()],
            'active_trip': trip_view(db, active) if active else None}


@router.post('')
def create_crew(payload: CrewCreate, operator: Operator = Depends(get_current_operator), db: Session = Depends(get_db)):
    if db.query(Crew).filter_by(phone=payload.phone).first():
        raise HTTPException(409, 'Phone is already registered')
    crew = Crew(operator_id=operator.id, name=payload.name, phone=payload.phone, role=payload.role, hashed_password=hash_password(payload.password))
    db.add(crew)
    commit_unique(db)
    return {'id': crew.id, 'name': crew.name, 'phone': crew.phone, 'role': crew.role}


@router.get('')
def list_crew(operator: Operator = Depends(get_current_operator), db: Session = Depends(get_db)):
    return [{'id': c.id, 'name': c.name, 'phone': c.phone, 'role': c.role} for c in db.query(Crew).filter_by(operator_id=operator.id).all()]


@router.patch('/{crew_id}')
def update_crew(crew_id: int, payload: CrewUpdate, operator: Operator = Depends(get_current_operator), db: Session = Depends(get_db)):
    member = db.query(Crew).filter_by(id=crew_id, operator_id=operator.id).with_for_update().first()
    if not member:
        raise HTTPException(404, 'Crew member not found')
    for field, value in payload.model_dump(exclude_unset=True).items():
        if value is None:
            raise HTTPException(422, 'Crew fields cannot be null')
        if field == 'password':
            member.hashed_password = hash_password(value)
        else:
            setattr(member, field, value)
    commit_unique(db)
    return {'id': member.id, 'name': member.name, 'phone': member.phone, 'role': member.role}
