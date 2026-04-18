import CoreLocation
import Foundation

/// A single point in a recorded trip route.
///
/// Persisted as JSON inside `TripEntity.routePolyline`. Kept compact so long
/// trips don't bloat Core Data — only lat/lng/timestamp are required; speed
/// is optional and only sent to TollGuru when available.
struct RouteWaypoint: Codable, Equatable {
    let latitude: Double
    let longitude: Double
    let timestamp: Date
    let speedMetersPerSecond: Double?

    init(latitude: Double, longitude: Double, timestamp: Date, speedMetersPerSecond: Double? = nil) {
        self.latitude = latitude
        self.longitude = longitude
        self.timestamp = timestamp
        self.speedMetersPerSecond = speedMetersPerSecond
    }

    init(location: CLLocation) {
        self.latitude = location.coordinate.latitude
        self.longitude = location.coordinate.longitude
        self.timestamp = location.timestamp
        self.speedMetersPerSecond = location.speed >= 0 ? location.speed : nil
    }
}

extension TripEntity {
    /// Decoded route waypoints. Empty if nothing recorded or decoding failed.
    var waypoints: [RouteWaypoint] {
        get {
            guard let data = routePolyline else { return [] }
            return (try? JSONDecoder.tollTracker.decode([RouteWaypoint].self, from: data)) ?? []
        }
        set {
            routePolyline = try? JSONEncoder.tollTracker.encode(newValue)
        }
    }
}

extension JSONDecoder {
    static let tollTracker: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}

extension JSONEncoder {
    static let tollTracker: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()
}
