package com.gdsty.campus

import android.app.Application

class CampusApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        Prefs.init(this)
        CookieJar.load()
    }
}
