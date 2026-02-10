//
//  Item.swift
//  TaxPrep for Creatives
//
//  Created by Ken on 2/9/26.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
