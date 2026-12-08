"""Адаптер геокодування [HTTP-клієнт, Google Maps API]: адреса -> координати, район, відстань."""
import math

import httpx

from app.config import settings


class GeocodingAdapter:
    URL = "https://maps.googleapis.com/maps/api/geocode/json"

    @property
    def enabled(self) -> bool:
        return bool(settings.google_maps_api_key)

    def geocode(self, address: str) -> dict | None:
        """Повертає {'lat', 'lng', 'district'} або None, якщо ключ не задано чи адресу не знайдено."""
        if not self.enabled:
            return None
        try:
            r = httpx.get(self.URL, params={"address": address, "key": settings.google_maps_api_key,
                                            "language": "uk"}, timeout=5)
            data = r.json()
        except Exception:
            return None
        if data.get("status") != "OK" or not data.get("results"):
            return None
        res = data["results"][0]
        district = None
        for comp in res.get("address_components", []):
            if {"sublocality_level_1", "sublocality", "administrative_area_level_2"} & set(comp.get("types", [])):
                district = comp["long_name"].replace(" район", "").strip()
                break
        loc = res["geometry"]["location"]
        return {"lat": loc["lat"], "lng": loc["lng"], "district": district}

    @staticmethod
    def distance_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
        r = 6371.0
        p1, p2 = math.radians(lat1), math.radians(lat2)
        dp, dl = p2 - p1, math.radians(lng2 - lng1)
        a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
        return round(2 * r * math.asin(math.sqrt(a)), 1)
