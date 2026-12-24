"""Sends the data only "wakeup" push to the FCM topic the Folio app listens on.

The push carries no KRÉTA data. It only wakes the app, which then fetches
KRÉTA itself and shows a notification for what is new.

Needs FCM_SERVICE_ACCOUNT: the JSON key of a service account of the Firebase
project (Project settings > Service accounts > Generate new private key).
"""

import json
import os
import sys

import requests
from google.auth.transport.requests import Request
from google.oauth2 import service_account

TOPIC = "wakeup"


def main() -> int:
    info = json.loads(os.environ["FCM_SERVICE_ACCOUNT"])
    credentials = service_account.Credentials.from_service_account_info(
        info, scopes=["https://www.googleapis.com/auth/firebase.messaging"]
    )
    credentials.refresh(Request())

    response = requests.post(
        f"https://fcm.googleapis.com/v1/projects/{info['project_id']}/messages:send",
        headers={"Authorization": f"Bearer {credentials.token}"},
        json={
            "message": {
                "topic": TOPIC,
                "data": {"type": "wakeup"},
                "android": {
                    # high priority, or Doze holds it back for hours
                    "priority": "high",
                    # a phone that was offline gets one wakeup, not a pile
                    "collapse_key": "wakeup",
                    # an hour old wakeup is worth nothing, the next one is due
                    "ttl": "3000s",
                },
            }
        },
        timeout=30,
    )
    print(response.status_code, response.text)
    return 0 if response.ok else 1


if __name__ == "__main__":
    sys.exit(main())
