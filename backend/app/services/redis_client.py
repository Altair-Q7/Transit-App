"""Redis in deployment; an explicit, one-process memory adapter for learning locally."""
import time
from functools import lru_cache

import redis.asyncio as aioredis
from redis.asyncio.retry import Retry
from redis.backoff import NoBackoff

from app.core.config import settings


class MemoryRedis:
    def __init__(self):
        self.data = {}
        self.expires = {}

    def _read(self, key):
        if self.expires.get(key, float('inf')) <= time.monotonic():
            self.data.pop(key, None)
            self.expires.pop(key, None)
        return self.data.get(key)

    async def ping(self):
        return True

    async def get(self, key):
        return self._read(key)

    async def incr(self, key):
        value = int(self._read(key) or 0) + 1
        self.data[key] = value
        return value

    async def expire(self, key, seconds):
        self.expires[key] = time.monotonic() + seconds

    async def delete(self, key):
        self.data.pop(key, None)
        self.expires.pop(key, None)

    async def hset(self, key, mapping):
        self.data[key] = {k: str(v) for k, v in mapping.items()}

    async def hgetall(self, key):
        return self._read(key) or {}

    async def publish(self, channel, payload):
        return 0


@lru_cache
def get_redis():
    if settings.storage_backend == 'memory':
        return MemoryRedis()
    return aioredis.from_url(settings.redis_url, decode_responses=True,
                            socket_connect_timeout=3, socket_timeout=3,
                            retry=Retry(NoBackoff(), 0))


async def set_live_position(trip_id, lat, lng, speed_kmh, ts):
    client = get_redis()
    key = f'trip:live:{trip_id}'
    await client.hset(key, mapping={'lat': lat, 'lng': lng, 'speed_kmh': speed_kmh or 0, 'ts': ts})
    await client.expire(key, 1800)


async def get_live_position(trip_id):
    return await get_redis().hgetall(f'trip:live:{trip_id}') or None


async def clear_live_position(trip_id):
    await get_redis().delete(f'trip:live:{trip_id}')
