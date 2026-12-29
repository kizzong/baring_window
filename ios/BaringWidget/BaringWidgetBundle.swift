//
//  BaringWidgetBundle.swift
//  BaringWidget
//
//  Created by 김지홍 on 1/28/26.
//

import WidgetKit
import SwiftUI

@main
struct BaringWidgetBundle: WidgetBundle {
    var body: some Widget {
        BaringWidget()
        BaringSmallWidget()
        TodoWidget()
        BaringWidgetLiveActivity()
        if #available(iOS 18.0, *) {
            BaringWidgetControl()
        }
    }
}
