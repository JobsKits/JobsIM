//
//  IMLocationService.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import MapKit
import Contacts
import Foundation
import CoreLocation
import JobsIMCore  // 即时通讯基础模型与协议

@MainActor
final class IMLocationService {

    private let session = IMSession.shared

    func ownLocationEnabled() async throws -> Bool {
        return try await request("me/location")["enabled"] == .bool(true)
    }

    func currentProfileAddress() async throws -> String {
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let location = try await IMForegroundLocation().read(accuracy: kCLLocationAccuracyNearestTenMeters)
        try verifyAccount(namespace: namespace,
                          family: family)
        guard CLLocationCoordinate2DIsValid(location.coordinate),
              location.horizontalAccuracy >= 0,
              abs(location.timestamp.timeIntervalSinceNow) < 120 else {
            throw LocationError.unavailable
        }
        let locale = Locale(identifier: IMStrings.effectiveLanguage)
        let formatted: String
        if #available(iOS 26.0, *) {
            guard let request = MKReverseGeocodingRequest(location: location) else {
                throw LocationError.unavailable
            }
            request.preferredLocale = locale
            formatted = try await request.mapItems.first?.address?.fullAddress ?? ""
        } else {
            let places = try await CLGeocoder().reverseGeocodeLocation(location,
                                                                       preferredLocale: locale)
            guard let place = places.first else {
                throw LocationError.unavailable
            }
            if let postal = place.postalAddress {
                formatted = CNPostalAddressFormatter.string(from: postal,
                                                            style: .mailingAddress)
            } else {
                formatted = [place.name,
                             place.locality,
                             place.administrativeArea,
                             place.country]
                    .compactMap {
                        $0
                    }
                    .joined(separator: "\n")
            }
        }
        try verifyAccount(namespace: namespace,
                          family: family)
        let address = formatted.components(separatedBy: .newlines)
            .map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            .filter {
                !$0.isEmpty
            }
            .joined(separator: IMStrings.text("locationRegionSeparator"))
        guard !address.isEmpty else {
            throw LocationError.unavailable
        }
        return String(address.unicodeScalars.prefix(200))
    }

    func oneTimeMapLink() async throws -> URL {
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let location = try await IMForegroundLocation().read()
        guard !Task.isCancelled,
              namespace == session.namespace,
              family == session.currentCredentialPair?.familyID,
              CLLocationCoordinate2DIsValid(location.coordinate),
              location.horizontalAccuracy >= 0,
              abs(location.timestamp.timeIntervalSinceNow) < 120 else {
            throw LocationError.unavailable
        }
        let coordinate = location.coordinate
        let latitude = (coordinate.latitude * 1000).rounded() / 1000
        let longitude = (coordinate.longitude * 1000).rounded() / 1000
        var link = URLComponents()
        link.scheme = "https"
        link.host = "maps.apple.com"
        link.path = "/place"
        link.queryItems = [URLQueryItem(name: "coordinate",
                                        value: "\(latitude),\(longitude)")]
        guard let url = link.url else {
            throw LocationError.unavailable
        }
        return url
    }

    static func sharedMapLink(in text: String) -> URL? {
        guard let link = URLComponents(string: text),
              link.scheme == "https",
              link.host == "maps.apple.com",
              link.user == nil,
              link.password == nil,
              link.port == nil,
              link.path == "/place",
              link.fragment == nil,
              let query = link.queryItems,
              query.count == 1,
              let coordinates = query.first,
              coordinates.name == "coordinate",
              let value = coordinates.value else {
            return nil
        }
        let fields = value.split(separator: ",",
                                 omittingEmptySubsequences: false)
        guard fields.count == 2,
              let latitude = Double(fields[0]),
              let longitude = Double(fields[1]),
              CLLocationCoordinate2DIsValid(CLLocationCoordinate2D(latitude: latitude,
                                                                   longitude: longitude)) else {
            return nil
        }
        return link.url
    }

    func setSharing(_ enabled: Bool) async throws {
        var body: [String: IMJSON] = [:]
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        try verifyContext(namespace: namespace,
                          family: family)
        if enabled {
            let location = try await IMForegroundLocation().read()
            guard CLLocationCoordinate2DIsValid(location.coordinate),
                  (0...30_000).contains(location.horizontalAccuracy),
                  abs(location.timestamp.timeIntervalSinceNow) <= 120 else {
                throw LocationError.unavailable
            }
            let places = try await CLGeocoder().reverseGeocodeLocation(location)
            guard let place = places.first else {
                throw LocationError.unavailable
            }
            var region: [String] = []
            for name in [place.locality,
                         place.subAdministrativeArea,
                         place.administrativeArea].compactMap({
                             $0
                         })
            where !name.isEmpty && !region.contains(name) {
                region.append(name)
            }
            guard !region.isEmpty else {
                throw LocationError.unavailable
            }
            body = [
                "region": .string(region.joined(separator: IMStrings.text("locationRegionSeparator"))),
                "latitudeTenths": .number(Decimal(Int((location.coordinate.latitude * 10).rounded()))),
                "longitudeTenths": .number(Decimal(Int((location.coordinate.longitude * 10).rounded()))),
            ]
        }
        try verifyContext(namespace: namespace,
                          family: family)
        let result = try await request("me/location",
                                       method: enabled ? "PUT" : "DELETE",
                                       body: body)
        guard result["enabled"] == .bool(enabled) else {
            throw LocationError.unavailable
        }
    }

    func peerLocation(conversationID: String) async throws -> String? {
        guard UUID(uuidString: conversationID) != nil,
              !session.demo else {
            return nil
        }
        let response = try await request("conversations/" + conversationID + "/location")
        let region = response["region"].text
        return response["enabled"] == .bool(true) && !region.isEmpty ? region : nil
    }

    private func request(
        _ path: String,
        method: String = "GET",
        body: [String: IMJSON] = [:]
    ) async throws -> IMJSON {
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        try verifyContext(namespace: namespace,
                          family: family)
        let result = try await session.action(path,
                                              method: method,
                                              body: body)
        try verifyContext(namespace: namespace,
                          family: family)
        return result
    }

    private func verifyContext(
        namespace: IMNamespace,
        family: String?
    ) throws {
        try verifyAccount(namespace: namespace,
                          family: family)
        guard !session.demo,
              session.token != nil else {
            throw LocationError.connection
        }
    }

    private func verifyAccount(
        namespace: IMNamespace,
        family: String?
    ) throws {
        guard !Task.isCancelled,
              session.namespace == namespace,
              session.currentCredentialPair?.familyID == family else {
            throw CancellationError()
        }
    }

    enum LocationError: LocalizedError {

        case permission
        case unavailable
        case connection

        var errorDescription: String? {
            switch self {
            /// The user can grant foreground permission in system settings.
            case .permission:
                return IMStrings.text("locationPermissionRequired")
            /// Device data did not resolve to a supported region.
            case .unavailable:
                return IMStrings.text("locationUnavailable")
            /// Writes require an authenticated service connection.
            case .connection:
                return IMStrings.text("connectionNeeded")
            }
        }
    }
}

@MainActor
private final class IMForegroundLocation: NSObject,
                                          @preconcurrency CLLocationManagerDelegate {

    private lazy var manager = CLLocationManager()
    private var completion: CheckedContinuation<CLLocation, Error>?
    private var timeout: Task<Void, Never>?
    private var requesting = false

    func read(accuracy: CLLocationAccuracy = kCLLocationAccuracyKilometer) async throws -> CLLocation {
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { completion in
                guard !Task.isCancelled else {
                    completion.resume(throwing: CancellationError())
                    return
                }
                self.completion = completion
                manager.desiredAccuracy = accuracy
                manager.delegate = self
                timeout = Task { [weak self] in
                    do {
                        try await Task.sleep(for: .seconds(60))
                        self?.resolve(.failure(IMLocationService.LocationError.unavailable))
                    } catch {
                        return
                    }
                }
                updateAuthorization()
            }
        } onCancel: { [weak self] in
            Task { @MainActor in
                self?.resolve(.failure(CancellationError()))
            }
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        updateAuthorization()
    }

    private func updateAuthorization() {
        guard completion != nil else {
            return
        }
        switch manager.authorizationStatus {
        /// The app requests permission after a location action.
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        /// Each caller requests a foreground reading at its needed accuracy.
        case .authorizedAlways, .authorizedWhenInUse:
            if !requesting {
                requesting = true
                manager.requestLocation()
            }
        /// Permission remains off when the system refuses location access.
        case .restricted, .denied:
            resolve(.failure(IMLocationService.LocationError.permission))
        /// Unknown authorization states never submit a location.
        @unknown default:
            resolve(.failure(IMLocationService.LocationError.unavailable))
        }
    }

    func locationManager(
        _ manager: CLLocationManager,
        didUpdateLocations locations: [CLLocation]
    ) {
        guard let location = locations.last else {
            resolve(.failure(IMLocationService.LocationError.unavailable))
            return
        }
        resolve(.success(location))
    }

    func locationManager(
        _ manager: CLLocationManager,
        didFailWithError error: Error
    ) {
        resolve(.failure(IMLocationService.LocationError.unavailable))
    }

    private func resolve(_ result: Result<CLLocation, Error>) {
        guard let completion else {
            return
        }
        self.completion = nil
        timeout?.cancel()
        timeout = nil
        manager.delegate = nil
        manager.stopUpdatingLocation()
        completion.resume(with: result)
    }
}
