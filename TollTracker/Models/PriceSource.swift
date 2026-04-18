import Foundation

enum PriceSource: String, Codable {
    case api
    case seed
    case userCorrected
}
