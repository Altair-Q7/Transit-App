"""Create the explicitly enabled three-account testing fleet.

Run after migrations with ENABLE_DEMO_ACCOUNTS=true and DEMO_ACCOUNT_PASSWORD
set. This command never creates live trips or simulated GPS positions.
"""
import argparse

from app.core.config import settings
from app.core.security import hash_password
from app.db.session import SessionLocal
from app.models import Bus, Crew, Operator, Route, Stop

OPERATOR_EMAIL = 'operator@demo.sarathy.app'
CREW_PHONES = ('9999000001', '9999000002')
ROUTES = (
    ('Demo · Aluva → Edappally', 'Aluva', 'Edappally', (
        ('Aluva Metro', 10.1096, 76.3495), ('Companypady', 10.0824, 76.3460),
        ('Kalamassery', 10.0510, 76.3158), ('Edappally', 10.0254, 76.3072),
    )),
    ('Demo · Edappally → Kakkanad', 'Edappally', 'Kakkanad', (
        ('Edappally', 10.0254, 76.3072), ('Palarivattom', 10.0057, 76.3110),
        ('Vazhakkala', 10.0105, 76.3451), ('Kakkanad Civil Station', 10.0159, 76.3419),
    )),
)


def seed_demo(*, reset_passwords=False):
    if not settings.demo_mode:
        raise RuntimeError('Demo seeding requires ENABLE_DEMO_ACCOUNTS=true and ENV=development or demo')
    password = settings.demo_account_password
    if len(password) < 12:
        raise RuntimeError('Set DEMO_ACCOUNT_PASSWORD to at least 12 characters')
    with SessionLocal() as db:
        operator = db.query(Operator).filter_by(email=OPERATOR_EMAIL).first()
        if not operator:
            operator = Operator(name='Sarathy Demo Fleet', email=OPERATOR_EMAIL, hashed_password=hash_password(password))
            db.add(operator)
            db.flush()
        elif reset_passwords:
            operator.hashed_password = hash_password(password)
        for index, phone in enumerate(CREW_PHONES, 1):
            crew = db.query(Crew).filter_by(phone=phone).first()
            if crew and crew.operator_id != operator.id:
                raise RuntimeError(f'Demo phone {phone} already belongs to another fleet. Use a fresh demo database; existing accounts are never reassigned.')
            if not crew:
                db.add(Crew(operator_id=operator.id, name=f'Demo Crew {index}', phone=phone,
                            role='driver', hashed_password=hash_password(password)))
            elif reset_passwords:
                crew.hashed_password = hash_password(password)
            registration = f'DEMO-0{index}'
            bus = db.query(Bus).filter_by(registration_number=registration).first()
            if bus and bus.operator_id != operator.id:
                raise RuntimeError(f'Demo bus {registration} already belongs to another fleet')
            if not bus:
                db.add(Bus(operator_id=operator.id, registration_number=registration, capacity=45))
        for name, origin, destination, points in ROUTES:
            route = db.query(Route).filter_by(operator_id=operator.id, name=name).first()
            if route:
                continue
            route = Route(operator_id=operator.id, name=name, origin=origin, destination=destination,
                          is_sample=True, shape=[[longitude, latitude] for _, latitude, longitude in points])
            db.add(route)
            db.flush()
            for sequence, (stop_name, latitude, longitude) in enumerate(points):
                db.add(Stop(route_id=route.id, name=stop_name, sequence=sequence,
                            latitude=latitude, longitude=longitude))
        db.commit()
    print('Demo fleet ready: operator@demo.sarathy.app; crew 9999000001 and 9999000002.')
    print('Passwords come from DEMO_ACCOUNT_PASSWORD. No live trips or synthetic GPS were created.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--reset-passwords', action='store_true', help='Explicitly replace the three demo passwords from the configured secret')
    arguments = parser.parse_args()
    seed_demo(reset_passwords=arguments.reset_passwords)
