#!/usr/bin/env python3
"""Verify friend request metadata and media on an explicitly selected isolated HTTPS fixture."""

import argparse
import hashlib
import json
import pathlib
import secrets
import ssl
import struct
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
import zlib


parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--environment-file", required=True)
parser.add_argument("--video", type=pathlib.Path, help="An optional synthetic MP4")
parser.add_argument("--sync", action="store_true", help="Also verify live snapshot and removal delta")
args = parser.parse_args()
fixture = json.loads(pathlib.Path(args.environment_file).read_text())
base = fixture["serverURL"]
tls = ssl.create_default_context(cafile=fixture["caPath"])
tokens = []
checks = 0


def call(method, path, token=None, body=None, expected=200, *, content_type=None, binary=False):
    global checks
    headers = {}
    if token:
        headers["Authorization"] = "Bearer " + token
    if body is not None:
        headers["Content-Type"] = content_type or "application/json"
        if not isinstance(body, bytes):
            body = json.dumps(body).encode()
    request = urllib.request.Request(base + path, data=body, headers=headers, method=method)
    try:
        with urllib.request.urlopen(request, context=tls, timeout=20) as response:
            actual, data = response.status, response.read()
    except urllib.error.HTTPError as error:
        actual, data = error.code, error.read()
    if actual != expected:
        problem = json.loads(data).get("error", {}).get("code", "") if data.startswith(b"{") else ""
        raise AssertionError((method, path, actual, expected, problem))
    checks += 1
    return data if binary else json.loads(data) if data else None


def register(prefix):
    name = prefix + secrets.token_hex(7)
    account = call("POST", "/api/auth/register", body={
        "username": name, "password": "Friend verification test " + secrets.token_hex(16),
        "deviceName": "Friend verification fixture", "requestId": str(uuid.uuid4()),
    })
    tokens.append(account["token"])
    assert account["user"]["username"] == name
    return account


def fixture_png():
    def chunk(kind, data):
        checksum = zlib.crc32(kind + data) & 0xffffffff
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", checksum)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 8, 8, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress((b"\0" + bytes((25, 70, 110)) * 8) * 8)) + chunk(b"IEND", b""))


def upload(account, data, filename, mime, path="/api/media/contact-verification"):
    boundary = "ContactVerification" + secrets.token_hex(12)
    part = b"--" + boundary.encode()
    fields = {
        "requestId": str(uuid.uuid4()), "userId": account["user"]["id"], "deviceId": account["deviceId"],
        "familyId": account["familyId"], "restoreEpoch": account["restoreEpoch"],
        "name": filename, "size": str(len(data)), "sha256": hashlib.sha256(data).hexdigest(),
    }
    body = b"".join(
        part + b'\r\nContent-Disposition: form-data; name="' + key.encode() + b'"\r\n\r\n' + value.encode() + b"\r\n"
        for key, value in fields.items()
    )
    body += (part + b'\r\nContent-Disposition: form-data; name="file"; filename="' + filename.encode()
             + b'"\r\nContent-Type: ' + mime.encode() + b"\r\n\r\n" + data + b"\r\n" + part + b"--\r\n")
    result = call("POST", path, account["token"], body, content_type="multipart/form-data; boundary=" + boundary)
    assert result["uploadState"] == "committed" and result["sha256"] == fields["sha256"]
    return result


def request_body(peer, **verification):
    return {"userId": peer["user"]["id"], "requestId": str(uuid.uuid4()), **verification}


def projection(account, request_id):
    requests = call("GET", "/api/contacts", account["token"])["requests"]
    return next((item for item in requests if item["id"] == request_id), {})


def settle(account, request_id):
    call("POST", "/api/contacts/requests/" + request_id + "/reject", account["token"], {})

def sync_snapshot(account, store):
    token = account["token"]
    snapshot = call("POST", "/api/sync/snapshots", token, {
        "requestId": str(uuid.uuid4()), "storeGeneration": store, "schemaVersion": "1", "pageSize": 50,
    }, 201)
    base_path = "/api/sync/snapshots/" + snapshot["snapshotId"]
    pages = [call("GET", f"{base_path}/pages/{entry['page']}", token)
             for entry in snapshot["pageManifest"]]
    result = call("POST", base_path + "/validate", token, {
        "pageDigests": [entry["digest"] for entry in snapshot["pageManifest"]],
    })
    assert all(page["installable"] for page in pages) and result["canInstall"]
    return result["boundaryToken"], [item for page in pages for item in page["items"]]

def wait_for_request_removal(account, cursor, request_id):
    deadline = time.monotonic() + 15
    while time.monotonic() < deadline:
        query = urllib.parse.urlencode({"cursor": cursor, "limit": 50})
        page = call("GET", "/api/sync/changes?" + query, account["token"])
        for event in page["items"]:
            if event.get("ref", {}).get("id") == request_id:
                assert event["projection"]["state"] == "available"
                assert event["projection"]["object"] == {"id": request_id, "state": "removed"}
                return
        cursor = page["cursor"]
        time.sleep(0.2)
    raise AssertionError("Recipient-facing request removal was not published")


try:
    sender, recipient, outsider = (register(prefix) for prefix in ("JobsSender", "JobsReceiver", "JobsThird"))
    sender_token, recipient_token, outsider_token = (it["token"] for it in (sender, recipient, outsider))
    request_path = "/api/contacts/requests"
    legacy = call("POST", request_path, sender_token, request_body(recipient))
    settle(recipient, legacy["id"])
    legacy_row = projection(recipient, legacy["id"])
    assert legacy_row["requesterName"] == sender["user"]["username"] and legacy_row["createdAt"]
    assert "verificationText" not in legacy_row and "verificationAttachmentId" not in legacy_row
    legacy_path = request_path + "/" + legacy["id"]
    call("DELETE", legacy_path, outsider_token, expected=404)
    call("DELETE", legacy_path, sender_token, expected=404)
    assert call("DELETE", legacy_path, recipient_token) == {"id": legacy["id"], "deleted": True}
    assert not projection(recipient, legacy["id"])
    assert projection(sender, legacy["id"])["state"] == "rejected"
    call("POST", request_path, sender_token, request_body(recipient, verificationText="   "), 400)
    call("POST", request_path, sender_token, request_body(recipient, verificationText="书" * 501), 400)
    note = "同一项目的 Jobs 同事"
    text_request = request_body(recipient, verificationText=" " + note + " ")
    text_result = call("POST", request_path, sender_token, text_request)
    assert call("POST", request_path, sender_token, text_request) == text_result
    call("POST", request_path, sender_token, {**text_request, "verificationText": note + "。"}, 409)
    assert projection(recipient, text_result["id"])["verificationText"] == note
    assert not projection(outsider, text_result["id"])
    if args.sync:
        store = str(uuid.uuid4())
        call("PUT", "/api/sync/device", recipient_token, {
            "requestId": str(uuid.uuid4()), "storeGeneration": store,
        })
        cursor, before = sync_snapshot(recipient, store)
        assert any(item["ref"]["id"] == text_result["id"] for item in before)
    text_path = request_path + "/" + text_result["id"]
    call("DELETE", text_path, recipient_token)
    call("DELETE", text_path, recipient_token)
    assert not projection(recipient, text_result["id"])
    assert projection(sender, text_result["id"])["state"] == "rejected"
    call("POST", text_path + "/accept", recipient_token, {}, 409)
    if args.sync:
        wait_for_request_removal(recipient, cursor, text_result["id"])
        _, after = sync_snapshot(recipient, store)
        assert all(item["ref"]["id"] != text_result["id"] for item in after)

    photo = fixture_png()
    attachment = upload(sender, photo, "verification.png", "image/png")
    url = attachment["url"]
    call("GET", url, sender_token, expected=404)
    call("GET", url, recipient_token, expected=404)
    call("POST", request_path, outsider_token, request_body(recipient, verificationAttachmentId=attachment["id"]), 404)
    chat_media = upload(sender, photo, "chat.png", "image/png", path="/api/media")
    call("POST", request_path, sender_token, request_body(recipient, verificationAttachmentId=chat_media["id"]), 404)
    photo_result = call("POST", request_path, sender_token,
                        request_body(recipient, verificationAttachmentId=attachment["id"]))
    fields = projection(recipient, photo_result["id"])
    assert fields["verificationAttachmentId"] == attachment["id"]
    assert fields["verificationAttachmentName"] == "verification.png" and fields["verificationAttachmentType"] == "image/png"
    assert call("GET", url, recipient_token, binary=True) == photo
    assert call("GET", url, sender_token, binary=True) == photo
    call("GET", url, outsider_token, expected=404)
    call("GET", "/api/media/" + attachment["id"], sender_token, expected=404)
    call("POST", request_path, sender_token,
         request_body(outsider, verificationAttachmentId=attachment["id"]), 409)
    settle(recipient, photo_result["id"])

    if args.video:
        video = args.video.read_bytes()
        uploaded = upload(sender, video, "verification.mp4", "video/mp4")
        request = call("POST", request_path, sender_token,
                       request_body(recipient, verificationText=note, verificationAttachmentId=uploaded["id"]))
        video_row = projection(recipient, request["id"])
        assert video_row["verificationText"] == note and video_row["verificationAttachmentType"] == "video/mp4"
        assert call("GET", uploaded["url"], recipient_token, binary=True) == video
        settle(recipient, request["id"])
    call("PUT", "/api/blocks/" + sender["user"]["id"], recipient_token, {})
    call("GET", url, recipient_token, expected=404)
    blocked = projection(recipient, photo_result["id"])
    assert "verificationAttachmentId" not in blocked and "requesterName" not in blocked
    call("DELETE", request_path + "/" + photo_result["id"], recipient_token)
    call("DELETE", "/api/blocks/" + sender["user"]["id"], recipient_token)
    assert not projection(recipient, photo_result["id"])
    call("GET", url, recipient_token, expected=404)
    assert call("GET", url, sender_token, binary=True) == photo

    accepted = call("POST", request_path, sender_token, request_body(outsider))
    accepted_path = request_path + "/" + accepted["id"]
    call("POST", accepted_path + "/accept", outsider_token, {})
    call("DELETE", accepted_path, outsider_token)
    assert not projection(outsider, accepted["id"])
    assert projection(sender, accepted["id"])["state"] == "accepted"
    contacts = call("GET", "/api/contacts", outsider_token)["items"]
    assert any(contact["id"] == sender["user"]["id"] for contact in contacts)
    print(json.dumps({"status": "passed", "httpsAssertions": checks,
                      "syntheticVideo": bool(args.video), "syncVerified": args.sync}))
finally:
    for token in tokens:
        call("POST", "/api/auth/logout", token, {})
