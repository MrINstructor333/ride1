import math
import os
from typing import Tuple

import requests


def haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    R = 6371.0
    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlambda = math.radians(lon2 - lon1)
    a = math.sin(dphi / 2) ** 2 + math.cos(phi1) * math.cos(phi2) * math.sin(dlambda / 2) ** 2
    c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))
    return R * c


def send_sms(phone: str, message: str) -> Tuple[bool, str]:
    """Send an SMS using a configured provider.

    Providers supported via env variables:
    - SMS_PROVIDER=twilio
      TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN, TWILIO_FROM
    - SMS_PROVIDER=africastalking
      AFRICASTALKING_USERNAME, AFRICASTALKING_API_KEY, AFRICASTALKING_FROM(optional)

    Returns (ok, info). ok indicates SMS request succeeded (2xx from provider).
    """
    provider = (os.getenv("SMS_PROVIDER") or "").strip().lower()
    if not provider:
        return False, "provider_not_configured"

    try:
        if provider == "twilio":
            sid = os.getenv("TWILIO_ACCOUNT_SID")
            token = os.getenv("TWILIO_AUTH_TOKEN")
            from_num = os.getenv("TWILIO_FROM")
            if not (sid and token and from_num):
                return False, "twilio_env_missing"
            url = f"https://api.twilio.com/2010-04-01/Accounts/{sid}/Messages.json"
            data = {"From": from_num, "To": phone, "Body": message}
            resp = requests.post(url, data=data, auth=(sid, token), timeout=15)
            if 200 <= resp.status_code < 300:
                return True, "sent"
            return False, f"twilio_{resp.status_code}:{resp.text[:120]}"

        if provider == "africastalking":
            username = os.getenv("AFRICASTALKING_USERNAME")
            api_key = os.getenv("AFRICASTALKING_API_KEY")
            sender_id = os.getenv("AFRICASTALKING_FROM", "")
            if not (username and api_key):
                return False, "africastalking_env_missing"
            headers = {
                "apiKey": api_key,
                "Accept": "application/json",
                "Content-Type": "application/x-www-form-urlencoded",
            }
            # Docs: https://developers.africastalking.com/docs/sms/sending
            payload = {
                "username": username,
                "to": phone,
                "message": message,
            }
            if sender_id:
                payload["from"] = sender_id
            resp = requests.post("https://api.africastalking.com/version1/messaging",
                                  headers=headers, data=payload, timeout=15)
            if 200 <= resp.status_code < 300:
                return True, "sent"
            return False, f"africastalking_{resp.status_code}:{resp.text[:120]}"

        return False, "unsupported_provider"

    except Exception as e:
        return False, f"exception:{type(e).__name__}"
