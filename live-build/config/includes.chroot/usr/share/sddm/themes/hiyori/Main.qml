// SPDX-License-Identifier: MIT
import QtQuick

Login {
    auth: sddm
    sessions: sessionModel
    initialUser: userModel.lastUser
    initialSession: sessionModel.lastIndex
    colorMode: config.ColorMode || "light"
}
