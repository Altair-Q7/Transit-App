"""Optional Geoapify adapter; credentials stay on the server for search/routing."""
import httpx
from fastapi import APIRouter, HTTPException, Query, Request

from app.core.config import settings
from app.core.rate_limit import enforce_rate_limit

router = APIRouter(prefix='/geo', tags=['places and walking'])


async def fetch(path, params):
    if not settings.geoapify_api_key:
        raise HTTPException(503, 'Place search and walking directions are not available yet')
    try:
        async with httpx.AsyncClient(timeout=10) as client:
            response = await client.get(f'https://api.geoapify.com/v1/{path}', params={**params, 'apiKey': settings.geoapify_api_key})
        response.raise_for_status()
        return response.json()
    except (httpx.HTTPError, ValueError):
        raise HTTPException(502, 'The map service is temporarily unavailable')


@router.get('/search')
async def search(request: Request, q: str = Query(min_length=3, max_length=150)):
    await enforce_rate_limit(request, '30/minute', 'geo_search')
    data = await fetch('geocode/autocomplete', {'text': q, 'filter': 'countrycode:in', 'limit': 6, 'format': 'json'})
    return [{'id': p.get('place_id', p['formatted']), 'name': p['formatted'], 'latitude': p['lat'], 'longitude': p['lon']} for p in data.get('results', [])]


@router.get('/walk')
async def walk(request: Request, from_lat: float = Query(ge=-90, le=90), from_lng: float = Query(ge=-180, le=180),
               to_lat: float = Query(ge=-90, le=90), to_lng: float = Query(ge=-180, le=180)):
    await enforce_rate_limit(request, '30/minute', 'geo_walk')
    data = await fetch('routing', {'waypoints': f'{from_lat},{from_lng}|{to_lat},{to_lng}', 'mode': 'walk'})
    features = data.get('features', [])
    if not features:
        raise HTTPException(404, 'No walking route found')
    feature = features[0]
    geometry = feature['geometry']
    coordinates = geometry['coordinates']
    if geometry['type'] == 'MultiLineString':
        coordinates = [p for segment in coordinates for p in segment]
    return {'coordinates': coordinates, 'distance_m': feature['properties']['distance'], 'duration_s': feature['properties']['time']}
