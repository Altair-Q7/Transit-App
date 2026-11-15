"""Small operator/workshop workspace: fleet health and verified incident workflow."""
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.api.deps import get_current_operator
from app.db.session import get_db
from app.models.fleet import Bus
from app.models.operator import Operator
from app.models.trip import Incident, Trip, TripStatus
from app.schemas.schemas import IncidentUpdate
from app.services.transit import incident_view

router = APIRouter(prefix='/admin', tags=['operator workspace'])


def owned_incident(db, incident_id, operator):
    incident = db.query(Incident).join(Trip).join(Bus).filter(Incident.id == incident_id, Bus.operator_id == operator.id).first()
    if not incident:
        raise HTTPException(404, 'Incident not found')
    return incident


@router.get('/incidents')
def incidents(operator: Operator = Depends(get_current_operator), db: Session = Depends(get_db)):
    return [incident_view(i) for i in db.query(Incident).join(Trip).join(Bus).filter(Bus.operator_id == operator.id).order_by(Incident.reported_at.desc()).limit(200).all()]


@router.post('/incidents/{incident_id}/verify')
def verify_incident(incident_id: int, operator: Operator = Depends(get_current_operator), db: Session = Depends(get_db)):
    incident = owned_incident(db, incident_id, operator)
    incident.admin_verified = True
    incident.verified_at = datetime.now(timezone.utc)
    db.commit()
    return incident_view(incident)


@router.patch('/incidents/{incident_id}')
def update_incident(incident_id: int, payload: IncidentUpdate, operator: Operator = Depends(get_current_operator), db: Session = Depends(get_db)):
    incident = owned_incident(db, incident_id, operator)
    incident.work_status = payload.work_status
    db.commit()
    return incident_view(incident)


@router.get('/stats')
def platform_stats(operator: Operator = Depends(get_current_operator), db: Session = Depends(get_db)):
    return {'fleet_size': db.query(Bus).filter_by(operator_id=operator.id).count(),
            'active_trips': db.query(Trip).join(Bus).filter(Bus.operator_id == operator.id, Trip.status == TripStatus.ACTIVE).count(),
            'open_incidents': db.query(Incident).join(Trip).join(Bus).filter(Bus.operator_id == operator.id, Incident.work_status != 'resolved').count()}
