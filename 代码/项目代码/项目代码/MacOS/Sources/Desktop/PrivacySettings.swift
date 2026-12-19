//
//  PrivacySettings.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import CoreLocation
import MapKit
import SwiftUI

struct PrivacySettings: View {

    let session: ChatSession
    let task: DesktopSettings.Run
    @State private var values: [IMClient.Privacy: Bool] = [:]
    @State private var location: IMClient.Region?
    @State private var confirm = false

    var body: some View {
        Section {
            ForEach(IMClient.Privacy.allCases,
                    id: \.self) { option in
                Toggle(LocalizedStringKey(option == .discovery ? "usernameSearchAllowed" : "groupInvitationJoin"),
                       isOn: Binding(get: {
                           return values[option] ?? false
                       }, set: { value in
                           task {
                               values[option] = try await session.client.privacy(option,
                                                                               value: value)
                           }
                       }))
                    .disabled(values[option] == nil)
            }
        }
        .onAppear {
            load()
        }
        Section {
            Toggle("shareLocation",
                   isOn: Binding(get: {
                       return location?.enabled == true
                   }, set: { enabled in
                       if enabled {
                           confirm = true
                       } else {
                           task {
                               location = try await session.client.location(revoke: true)
                           }
                       }
                   }))
                .disabled(location == nil)
            if let region = location?.region {
                Text(verbatim: region)
            }
        } footer: {
            Text("shareLocationHint")
        }
        .confirmationDialog("shareLocation",
                            isPresented: $confirm,
                            titleVisibility: .visible) {
            Button("profileLocateAddress") {
                task {
                    let region = try await Self.approximation()
                    location = try await session.client.location(sharing: region)
                }
            }
        } message: {
            Text("shareLocationHint")
        }
        Button("reload") {
            load()
        }
    }

    private func load() {
        task {
            for option in IMClient.Privacy.allCases {
                values[option] = try await session.client.privacy(option)
            }
            location = try await session.client.location()
        }
    }

    // 一次授权操作仅上传城市和 0.1 度网格，定位超时立即停止。
    private static func approximation() async throws -> IMClient.Approximation {
        let point = try await withThrowingTaskGroup(of: CLLocation.self) { group in
            group.addTask {
                try await Task.sleep(for: .seconds(20))
                throw IMClientError("LOCATION_UNAVAILABLE")
            }
            group.addTask {
                for try await update in CLLocationUpdate.liveUpdates() {
                    if #available(macOS 15, *), update.authorizationDenied || update.authorizationDeniedGlobally {
                        throw IMClientError("LOCATION_PERMISSION")
                    }
                    if let point = update.location, point.horizontalAccuracy >= 0,
                       abs(point.timestamp.timeIntervalSinceNow) < 120 {
                        return point
                    }
                }
                throw IMClientError("LOCATION_UNAVAILABLE")
            }
            defer {
                group.cancelAll()
            }
            guard let point = try await group.next() else {
                throw IMClientError("LOCATION_UNAVAILABLE")
            }
            return point
        }
        let city: String?
        if #available(macOS 26, *) {
            let request = MKReverseGeocodingRequest(location: point)
            city = try await request?.mapItems.first?.addressRepresentations?.cityName
        } else {
            let placemark = try await CLGeocoder().reverseGeocodeLocation(point).first
            city = placemark?.locality ?? placemark?.subAdministrativeArea
        }
        guard let city, !city.isEmpty else {
            throw IMClientError("LOCATION_UNAVAILABLE")
        }
        return IMClient.Approximation(region: city,
                                      latitudeTenths: Int((point.coordinate.latitude * 10).rounded()),
                                      longitudeTenths: Int((point.coordinate.longitude * 10).rounded()))
    }
}
