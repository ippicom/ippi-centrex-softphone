//
//  FlexibleDecoding.swift
//  ippi Centrex Softphone
//

import Foundation

/// The ipbx-user API sends the same field with varying JSON types (ids as numbers or strings,
/// booleans as true, "true", 1 or "1"). These helpers never throw: unreadable means absent.
extension KeyedDecodingContainer {
    func decodeFlexibleString(forKey key: Key) -> String? {
        if let string = try? decodeIfPresent(String.self, forKey: key) { return string }
        if let int = try? decodeIfPresent(Int.self, forKey: key) { return String(int) }
        return nil
    }

    func decodeFlexibleInt(forKey key: Key) -> Int? {
        if let int = try? decodeIfPresent(Int.self, forKey: key) { return int }
        if let string = try? decodeIfPresent(String.self, forKey: key) { return Int(string) }
        return nil
    }

    func decodeFlexibleBool(forKey key: Key) -> Bool? {
        if let bool = try? decodeIfPresent(Bool.self, forKey: key) { return bool }
        if let int = try? decodeIfPresent(Int.self, forKey: key) { return int != 0 }
        if let string = try? decodeIfPresent(String.self, forKey: key) {
            switch string.lowercased() {
            case "true", "1": return true
            case "false", "0", "": return false
            default: return nil
            }
        }
        return nil
    }
}

/// `data` that is an object, or an array holding that object (show-user)
struct OneOrFirst<T: Decodable>: Decodable {
    let value: T

    init(from decoder: Decoder) throws {
        if let array = try? [T](from: decoder), let first = array.first {
            value = first
        } else {
            value = try T(from: decoder)
        }
    }
}
