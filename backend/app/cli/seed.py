"""python -m app.cli.seed — idempotent sample data, never fabricated live GPS."""
import os

from app.core.config import settings
from app.core.security import hash_password
from app.db.session import SessionLocal
from app.models import Bus, Crew, Operator, Route, Stop


def seed():
    if settings.env != 'development':
        raise RuntimeError('Sample seeding is restricted to ENV=development')
    with SessionLocal() as db:
        email = os.getenv('SAMPLE_OPERATOR_EMAIL', 'operator@example.com')
        operator = db.query(Operator).filter_by(email=email).first()
        if operator is None:
            operator = Operator(name='Sarathy Learning Fleet', email=email, hashed_password=hash_password(os.getenv('SAMPLE_PASSWORD', 'LearnSarathy2026!')))
            db.add(operator)
            db.flush()
        if not db.query(Crew).filter_by(phone='9999000001').first():
            db.add(Crew(operator_id=operator.id, name='Learning Crew', phone='9999000001', hashed_password=hash_password(os.getenv('SAMPLE_PASSWORD', 'LearnSarathy2026!'))))
        if not db.query(Bus).filter_by(registration_number='SAMPLE-01').first():
            db.add(Bus(operator_id=operator.id, registration_number='SAMPLE-01', capacity=45))
        if not db.query(Route).filter_by(operator_id=operator.id, name='Sample · Aluva → Edappally').first():
            points = [('Aluva Metro', 10.1096, 76.3495), ('Companypady', 10.0824, 76.3460),
                      ('Kalamassery', 10.0510, 76.3158), ('Edappally', 10.0254, 76.3072)]
            route = Route(operator_id=operator.id, name='Sample · Aluva → Edappally', origin='Aluva', destination='Edappally', is_sample=True,
                          shape=[[lng, lat] for _, lat, lng in points])
            db.add(route)
            db.flush()
            for index, (name, lat, lng) in enumerate(points):
                db.add(Stop(route_id=route.id, name=name, sequence=index, latitude=lat, longitude=lng))
        db.commit()
    print('Sample fleet ready. No active trip or synthetic GPS was created.')


if __name__ == '__main__':
    seed()
