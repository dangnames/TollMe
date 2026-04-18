import Foundation

struct SeedGantry {
    let id: UUID
    let name: String
    let latitude: Double
    let longitude: Double
    let tollTagPrice: Decimal
}

enum DFWSeedData {
    static let gantries: [SeedGantry] = [
        // Dallas North Tollway (DNT) gantries — northbound
        SeedGantry(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000001")!,
            name: "DNT - Spring Creek Pkwy",
            latitude: 33.0580,
            longitude: -96.7960,
            tollTagPrice: 0.91
        ),
        SeedGantry(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000002")!,
            name: "DNT - Parker Rd",
            latitude: 33.0150,
            longitude: -96.7830,
            tollTagPrice: 0.91
        ),
        SeedGantry(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000003")!,
            name: "DNT - Bush Turnpike",
            latitude: 32.9650,
            longitude: -96.7680,
            tollTagPrice: 1.51
        ),
        SeedGantry(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000004")!,
            name: "DNT - Keller Springs",
            latitude: 32.9150,
            longitude: -96.7530,
            tollTagPrice: 0.91
        ),
        SeedGantry(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000005")!,
            name: "DNT - Trinity Mills",
            latitude: 32.8900,
            longitude: -96.7500,
            tollTagPrice: 0.91
        ),
        // George Bush Turnpike (PGBT)
        SeedGantry(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000006")!,
            name: "PGBT - Midway Rd",
            latitude: 32.9620,
            longitude: -96.8380,
            tollTagPrice: 0.73
        ),
        SeedGantry(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000007")!,
            name: "PGBT - Josey Ln",
            latitude: 32.9650,
            longitude: -96.8750,
            tollTagPrice: 0.73
        ),
        // Sam Rayburn Tollway (SRT / 121)
        SeedGantry(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000008")!,
            name: "SRT 121 - Legacy Dr",
            latitude: 33.0730,
            longitude: -96.7500,
            tollTagPrice: 0.60
        ),
        SeedGantry(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000009")!,
            name: "SRT 121 - Custer Rd",
            latitude: 33.0780,
            longitude: -96.7150,
            tollTagPrice: 0.60
        ),
        // North Tarrant Express (NTE)
        SeedGantry(
            id: UUID(uuidString: "A0000001-0001-0001-0001-000000000010")!,
            name: "NTE - I-35W / I-820",
            latitude: 32.8060,
            longitude: -97.3130,
            tollTagPrice: 1.20
        ),
    ]
}
