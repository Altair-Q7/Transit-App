"""Authenticate each protected request against current database records."""
from fastapi import Depends, HTTPException
from fastapi.security import OAuth2PasswordBearer
from sqlalchemy.orm import Session

from app.core.security import decode_access_token
from app.db.session import get_db
from app.models.operator import Crew, Operator

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/api/v1/auth/operator/login")


def identity(token: str, role: str) -> dict:
    payload = decode_access_token(token)
    if not payload or payload.get("role") != role:
        raise HTTPException(401, "Invalid or expired token")
    try:
        int(payload["sub"])
    except (KeyError, ValueError, TypeError):
        raise HTTPException(401, "Invalid or expired token")
    return payload


def get_current_operator(token: str = Depends(oauth2_scheme), db: Session = Depends(get_db)) -> Operator:
    payload = identity(token, "operator")
    operator = db.get(Operator, int(payload["sub"]))
    if not operator:
        raise HTTPException(401, "Operator not found")
    return operator


def get_current_crew(token: str = Depends(oauth2_scheme), db: Session = Depends(get_db)) -> Crew:
    payload = identity(token, "crew")
    crew = db.get(Crew, int(payload["sub"]))
    if not crew or crew.operator_id != payload.get("operator_id"):
        raise HTTPException(401, "Crew account not found or assignment changed")
    return crew


def get_current_crew_claims(crew: Crew = Depends(get_current_crew)) -> dict:
    """Compatibility helper for callers needing token-shaped identity."""
    return {"sub": str(crew.id), "operator_id": crew.operator_id, "role": "crew"}
