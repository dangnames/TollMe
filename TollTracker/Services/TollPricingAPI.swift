import Foundation

struct TollPriceResult {
    let name: String
    let tollTagPrice: Decimal
}

/// A toll identified along a driven route by the pricing API.
struct ResolvedRouteToll: Equatable {
    /// Stable identifier provided by the API (e.g. TollGuru's gantry id, or a
    /// deterministic hash of name+location when the API doesn't supply one).
    let externalId: String
    let name: String
    let latitude: Double
    let longitude: Double
    let tagPrice: Decimal
    /// When the driver crossed this toll, according to the API's matching of
    /// the GPS trace to the gantry location.
    let crossedAt: Date?
}

protocol TollPricingProvider {
    func fetchTollPrice(latitude: Double, longitude: Double) async throws -> TollPriceResult
    func fetchTollsForRoute(waypoints: [RouteWaypoint]) async throws -> [ResolvedRouteToll]
}

enum TollPricingError: LocalizedError {
    case invalidResponse
    case networkError(Error)
    case noTollFound
    case missingAPIKey
    case emptyRoute

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "Invalid response from toll pricing API"
        case .networkError(let error): return "Network error: \(error.localizedDescription)"
        case .noTollFound: return "No toll found at this location"
        case .missingAPIKey: return "Toll pricing API key is not configured. Add it in Settings."
        case .emptyRoute: return "Route has no recorded waypoints"
        }
    }
}

final class TollGuruAPI: TollPricingProvider {
    private let apiKeyProvider: () -> String
    private let baseURL = "https://apis.tollguru.com/toll/v2"
    private let session: URLSession

    /// - Parameter apiKeyProvider: Closure that returns the current API key.
    ///   Called on every request so the key can be updated at runtime via
    ///   Settings without rebuilding the service.
    init(apiKeyProvider: @escaping () -> String = { TollGuruAPIKeyStore.currentKey() },
         session: URLSession = .shared) {
        self.apiKeyProvider = apiKeyProvider
        self.session = session
    }

    // MARK: - Single-point lookup (legacy, used by geofence fallback)

    func fetchTollPrice(latitude: Double, longitude: Double) async throws -> TollPriceResult {
        let apiKey = apiKeyProvider()
        guard !apiKey.isEmpty else { throw TollPricingError.missingAPIKey }

        var components = URLComponents(string: "\(baseURL)/toll-rate")!
        components.queryItems = [
            URLQueryItem(name: "lat", value: String(latitude)),
            URLQueryItem(name: "lng", value: String(longitude)),
        ]

        guard let url = components.url else {
            throw TollPricingError.invalidResponse
        }

        var request = URLRequest(url: url)
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            let (data, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse,
                  (200...299).contains(httpResponse.statusCode) else {
                throw TollPricingError.invalidResponse
            }

            return try parseTollResponse(data)
        } catch let error as TollPricingError {
            throw error
        } catch {
            throw TollPricingError.networkError(error)
        }
    }

    private func parseTollResponse(_ data: Data) throws -> TollPriceResult {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TollPricingError.invalidResponse
        }

        let name = json["name"] as? String ?? "Toll Gantry"
        let rates = json["rates"] as? [[String: Any]] ?? []

        var tagPrice: Decimal = 0
        for rate in rates {
            if let type = rate["type"] as? String, type == "tagPrice",
               let amount = rate["amount"] as? Double {
                tagPrice = Decimal(amount)
                break
            }
        }

        if tagPrice == 0, let amount = json["tagPrice"] as? Double {
            tagPrice = Decimal(amount)
        }

        return TollPriceResult(name: name, tollTagPrice: tagPrice)
    }

    // MARK: - Route-based toll lookup

    /// Sends a recorded GPS trace to TollGuru's routing endpoint and returns
    /// the list of tolls identified along the route.
    ///
    /// Implementation note: TollGuru's true raw-GPS-trace product (TollTally
    /// via `/gps-tracks-csv-upload`) is on a paid tier that free/self-serve
    /// keys don't have access to. Instead, we downsample the recorded trace
    /// to ~20 evenly spaced points and send them as `from` / `waypoints` /
    /// `to` to the free-tier `/origin-destination-waypoints` endpoint, which
    /// routes through them and returns tolls on the best-matching path.
    /// Close enough for typical commute/errand drives; users with very
    /// squiggly routes will see occasional mismatches.
    ///
    /// This is the primary detection path — it works nationwide because
    /// TollGuru maintains the gantry database; the app doesn't need to ship
    /// its own.
    func fetchTollsForRoute(waypoints: [RouteWaypoint]) async throws -> [ResolvedRouteToll] {
        guard waypoints.count >= 2 else { throw TollPricingError.emptyRoute }
        let apiKey = apiKeyProvider()
        guard !apiKey.isEmpty else { throw TollPricingError.missingAPIKey }

        // 20 total points (origin + 18 intermediates + destination) keeps us
        // well within TollGuru's limits and gives the router enough hinting
        // to follow the actual drive.
        let sampled = Self.downsample(waypoints, maxCount: 20)
        let origin = sampled.first!
        let destination = sampled.last!
        let intermediates = Array(sampled.dropFirst().dropLast())

        let url = URL(string: "\(baseURL)/origin-destination-waypoints")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "from": ["lat": origin.latitude, "lng": origin.longitude],
            "to": ["lat": destination.latitude, "lng": destination.longitude],
            "waypoints": intermediates.map { ["lat": $0.latitude, "lng": $0.longitude] },
            "serviceProvider": "here",
            "vehicleType": "2AxlesAuto",
            "departure_time": ISO8601DateFormatter().string(from: origin.timestamp),
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw TollPricingError.networkError(error)
        }

        guard let http = response as? HTTPURLResponse else {
            throw TollPricingError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            let snippet = String(data: data.prefix(500), encoding: .utf8) ?? ""
            print("TollGuru origin-destination-waypoints HTTP \(http.statusCode): \(snippet)")
            throw TollPricingError.invalidResponse
        }

        return try Self.parseRoutingResponse(data)
    }

    /// Parses the response from `/toll/v2/origin-destination-waypoints`.
    ///
    /// Response shape (abbreviated):
    /// ```
    /// {
    ///   "status": "OK",
    ///   "routes": [
    ///     {
    ///       "tolls": [
    ///         { "id": 113000400, "lat": ..., "lng": ..., "name": "...",
    ///           "road": "...", "tagCost": 0.96, "cashCost": null, ... }
    ///       ]
    ///     }
    ///   ]
    /// }
    /// ```
    /// We take the first route (TollGuru labels it as the "practical" /
    /// most-likely path) and extract its tolls.
    static func parseRoutingResponse(_ data: Data) throws -> [ResolvedRouteToll] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TollPricingError.invalidResponse
        }

        let tollArray: [[String: Any]]
        if let routes = json["routes"] as? [[String: Any]],
           let first = routes.first,
           let tolls = first["tolls"] as? [[String: Any]] {
            tollArray = tolls
        } else if let route = json["route"] as? [String: Any],
                  let tolls = route["tolls"] as? [[String: Any]] {
            tollArray = tolls
        } else if let tolls = json["tolls"] as? [[String: Any]] {
            tollArray = tolls
        } else {
            return []
        }

        return tollArray.compactMap(parseToll)
    }

    private static func parseToll(_ raw: [String: Any]) -> ResolvedRouteToll? {
        // Location can appear flat (`lat`/`lng`) or nested (`location.lat`).
        let lat: Double?
        let lng: Double?
        if let loc = raw["location"] as? [String: Any] {
            lat = (loc["lat"] as? Double) ?? (loc["latitude"] as? Double)
            lng = (loc["lng"] as? Double) ?? (loc["longitude"] as? Double)
        } else {
            lat = raw["lat"] as? Double
            lng = raw["lng"] as? Double
        }
        guard let latitude = lat, let longitude = lng else { return nil }

        // Build a descriptive name: prefer explicit name, fall back to road.
        let nameField = raw["name"] as? String
        let road = raw["road"] as? String
        let name: String
        switch (nameField, road) {
        case let (n?, r?) where !n.isEmpty && !r.isEmpty && n != r:
            name = "\(r) — \(n)"
        case let (n?, _) where !n.isEmpty:
            name = n
        case let (_, r?) where !r.isEmpty:
            name = r
        default:
            name = "Toll Gantry"
        }

        // Prefer tag price (most users have a toll tag). Fall back to cash.
        var tagPrice: Decimal = 0
        if let v = raw["tagCost"] as? Double {
            tagPrice = Decimal(v)
        } else if let v = raw["tagPriCost"] as? Double {
            tagPrice = Decimal(v)
        } else if let v = raw["prepaidCardCost"] as? Double {
            tagPrice = Decimal(v)
        } else if let v = raw["cashCost"] as? Double {
            tagPrice = Decimal(v)
        } else if let v = raw["licensePlateCost"] as? Double {
            tagPrice = Decimal(v)
        }

        // Stable external id for dedupe across re-scans. TollGuru's `id` is
        // an Int; coerce to String regardless.
        let externalId: String
        if let id = raw["id"] as? Int {
            externalId = String(id)
        } else if let id = raw["id"] as? String, !id.isEmpty {
            externalId = id
        } else {
            externalId = String(format: "%.5f,%.5f|%@", latitude, longitude, name)
        }

        return ResolvedRouteToll(
            externalId: externalId,
            name: name,
            latitude: latitude,
            longitude: longitude,
            tagPrice: tagPrice,
            crossedAt: nil // routing endpoint doesn't return per-toll timestamps
        )
    }

    /// Uniform stride downsample. Always keeps first and last point.
    static func downsample(_ points: [RouteWaypoint], maxCount: Int) -> [RouteWaypoint] {
        guard points.count > maxCount, maxCount > 1 else { return points }
        let stride = Double(points.count - 1) / Double(maxCount - 1)
        var result: [RouteWaypoint] = []
        result.reserveCapacity(maxCount)
        var lastIdx = -1
        for i in 0..<maxCount {
            let idx = min(points.count - 1, Int((Double(i) * stride).rounded()))
            // Guard against duplicate indices when points.count is close to maxCount.
            if idx != lastIdx {
                result.append(points[idx])
                lastIdx = idx
            }
        }
        return result
    }
}

/// Central source for the TollGuru API key. Reads UserDefaults first (so the
/// user can set it in Settings without rebuilding), falls back to Info.plist
/// for CI/dev builds that bake the key in.
enum TollGuruAPIKeyStore {
    static let userDefaultsKey = "tollGuruAPIKey"

    static func currentKey() -> String {
        if let stored = UserDefaults.standard.string(forKey: userDefaultsKey),
           !stored.isEmpty {
            return stored
        }
        return (Bundle.main.infoDictionary?["TOLLGURU_API_KEY"] as? String) ?? ""
    }

    static func setKey(_ key: String) {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            UserDefaults.standard.removeObject(forKey: userDefaultsKey)
        } else {
            UserDefaults.standard.set(trimmed, forKey: userDefaultsKey)
        }
    }

    static var isConfigured: Bool { !currentKey().isEmpty }
}
