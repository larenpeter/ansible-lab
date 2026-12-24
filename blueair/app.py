import asyncio
import os

import aiohttp
from aiohttp import web
from blueair_api import get_aws_devices

data = {}


def value(device, name):
    v = getattr(device, name, None)
    return v if isinstance(v, (int, float, str)) else None


async def poll():
    while True:
        try:
            async with aiohttp.ClientSession() as session:
                _, devices = await get_aws_devices(
                    username=os.environ["BLUEAIR_USER"],
                    password=os.environ["BLUEAIR_PASS"],
                    client_session=session,
                    region=os.environ.get("BLUEAIR_REGION", "us"),
                )
                device = devices[0]
                while True:
                    await device.refresh()
                    data.update(
                        pm25=value(device, "pm2_5"),
                        fan=value(device, "fan_speed"),
                        mode="Standby" if device.standby is True else "Night" if device.night_mode is True else "Auto" if device.fan_auto_mode is True else "Manual",
                        filter=value(device, "filter_usage_percentage"),
                    )
                    print(data, flush=True)
                    await asyncio.sleep(300)
        except Exception as e:
            data.clear()
            print("poll failed:", repr(e), flush=True)
            await asyncio.sleep(600)


async def index(request):
    return web.json_response(data)


async def main():
    app = web.Application()
    app.router.add_get("/", index)
    runner = web.AppRunner(app)
    await runner.setup()
    await web.TCPSite(runner, "0.0.0.0", 8000).start()
    await poll()


asyncio.run(main())
