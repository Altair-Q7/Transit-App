from fastapi import APIRouter
from app.api.v1.endpoints import admin, auth, crew, eta, fleet, geo, public, trips, ws

api_router = APIRouter()
for module in (auth, fleet, crew, trips, eta, public, admin, geo, ws):
    api_router.include_router(module.router)
