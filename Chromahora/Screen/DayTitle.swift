//
//  DayTitle.swift
//  Chromahora
//

import Foundation

nonisolated extension Date {
    /// The day, as in "Monday, September 21", read in `timeZone` rather than the device's, so a
    /// place in another zone names the day its own calendar shows. `.dateTime` always reads the
    /// device's zone.
    func dayTitle(in timeZone: TimeZone) -> String {
        formatted(Date.FormatStyle(timeZone: timeZone).weekday(.wide).month(.wide).day())
    }

    /// The day abbreviated, as in "Mon, Sep 21", for the watch's title, which the full title
    /// would overflow.
    func shortDayTitle(in timeZone: TimeZone) -> String {
        formatted(Date.FormatStyle(timeZone: timeZone).weekday(.abbreviated).month(.abbreviated).day())
    }
}

nonisolated extension Calendar {
    /// How many days after `start`'s date `end`'s is. Counted from noon to noon, since a day whose
    /// clocks go forward at midnight starts at 1 AM, less than a day before the next one does.
    func days(from start: Date, to end: Date) -> Int? {
        guard let startNoon = date(bySettingHour: 12, minute: 0, second: 0, of: start),
              let endNoon = date(bySettingHour: 12, minute: 0, second: 0, of: end) else {
            return nil
        }
        return dateComponents([.day], from: startNoon, to: endNoon).day
    }
}
