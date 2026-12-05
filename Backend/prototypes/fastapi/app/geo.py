"""MapLibre styles and optional server-side Geoapify routing/geocoding."""
from copy import deepcopy
import json, math
from pathlib import Path
from fastapi import APIRouter, Depends, Query
from pydantic import BaseModel, ConfigDict, Field
import httpx
from .config import settings
from .security import Actor, get_actor, fail

router=APIRouter(prefix='/maps',tags=['OpenStreetMap and Geoapify'])
TEMPLATE=json.loads((Path(__file__).resolve().parents[1]/'resources/openfreemap-liberty.json').read_text())

@router.get('/style.json')
def style(theme:str=Query('dark',pattern='^(dark|light)$')):
    result=deepcopy(TEMPLATE);dark=theme=='dark'
    palette={'land':'#1f232b' if dark else '#f4f3ef','water':'#172f40' if dark else '#c4e0eb','green':'#253a32' if dark else '#dce6d8','building':'#343a44' if dark else '#e0ddd5','road':'#52565d' if dark else '#ffffff','text':'#e9edf3' if dark else '#26313a','halo':'#242932' if dark else '#ffffff'}
    result['name']='Sarathy Night' if dark else 'Sarathy Day'
    result['metadata']={**result.get('metadata',{}),'sarathy:theme':theme,'sarathy:provider':'OpenFreeMap / OpenMapTiles / OpenStreetMap'}
    for layer in result['layers']:
        ident=layer['id'].lower();paint=layer.setdefault('paint',{})
        if layer['type']=='background':paint['background-color']=palette['land']
        elif layer['type']=='fill':
            paint['fill-color']=palette['water'] if 'water' in ident else palette['green'] if any(k in ident for k in ['park','wood','grass','landcover','landuse']) else palette['building'] if 'building' in ident else palette['land']
        elif layer['type']=='line' and any(k in ident for k in ['road','highway','motorway','tunnel','bridge']):
            paint['line-color']='#b49a46' if 'motorway' in ident else palette['road']
        elif layer['type']=='symbol' and 'text-field' in layer.get('layout',{}):
            paint['text-color']=palette['text'];paint['text-halo-color']=palette['halo'];paint['text-halo-width']=1.2
    return result

@router.get('/config')
def config():
    return {'provider':'OpenFreeMap','data':'OpenStreetMap','renderer':'MapLibre','geoapifyConfigured':bool(settings.geoapify_api_key),'routingAvailable':bool(settings.geoapify_api_key),'geocodingAvailable':bool(settings.geoapify_api_key),'styleLight':settings.public_base_url+'/api/v1/maps/style.json?theme=light','styleDark':settings.public_base_url+'/api/v1/maps/style.json?theme=dark','attribution':'© OpenStreetMap contributors · OpenMapTiles · OpenFreeMap','attributionUrl':'https://www.openstreetmap.org/copyright','demoStopsFictional':True}

def provider_get(path,params):
    if not settings.geoapify_api_key:fail(503,'Geoapify is not configured. Street maps remain available; address search and road routing require a provider key.')
    try:
        with httpx.Client(timeout=httpx.Timeout(12,connect=5)) as client:
            response=client.get('https://api.geoapify.com/'+path,params={**params,'apiKey':settings.geoapify_api_key})
        if response.status_code==429:fail(503,'The map provider quota is temporarily exhausted. Try again later.')
        if response.status_code!=200:fail(502,'The map provider could not complete this request.')
        return response.json()
    except (httpx.HTTPError,ValueError):fail(503,'The map provider is temporarily unavailable.')

@router.get('/search')
def search(q:str=Query(min_length=3,max_length=200),actor:Actor=Depends(get_actor)):
    data=provider_get('v1/geocode/search',{'text':q,'format':'geojson','limit':6,'filter':'countrycode:in'})
    return {'results':[{'id':f['properties'].get('place_id',''),'label':f['properties'].get('formatted',''),'latitude':f['geometry']['coordinates'][1],'longitude':f['geometry']['coordinates'][0]} for f in data.get('features',[])],'provider':'Geoapify'}

class Point(BaseModel):
    model_config=ConfigDict(extra='forbid',allow_inf_nan=False)
    latitude:float=Field(ge=-90,le=90)
    longitude:float=Field(ge=-180,le=180)
class Routing(BaseModel):
    model_config=ConfigDict(extra='forbid')
    waypoints:list[Point]=Field(min_length=2,max_length=30)
    mode:str='bus'

@router.post('/route')
def routing(body:Routing,actor:Actor=Depends(get_actor)):
    if body.mode!='bus':fail(422,'School bus routing uses bus mode.')
    data=provider_get('v1/routing',{'waypoints':'|'.join(f'{p.latitude},{p.longitude}' for p in body.waypoints),'mode':'bus','details':'route_details','format':'geojson'})
    features=data.get('features',[])
    if not features:fail(422,'No road route was found for these stops.')
    feature=features[0];props=feature.get('properties',{})
    return {'geometry':feature['geometry'],'distanceMetres':props.get('distance'),'durationSeconds':props.get('time'),'provider':'Geoapify','kind':'road','trafficAware':False,'attribution':'Powered by Geoapify | © OpenStreetMap contributors'}
