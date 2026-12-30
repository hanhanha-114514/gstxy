package com.gdsty.campus

import android.content.Context
import android.content.SharedPreferences

/** 本机偏好设置（不保存密码，只保存会话与界面选项）。 */
object Prefs {
    private lateinit var sp: SharedPreferences

    fun init(context: Context) {
        sp = context.applicationContext.getSharedPreferences("campus", Context.MODE_PRIVATE)
    }

    fun string(key: String, def: String = ""): String = sp.getString(key, def) ?: def
    fun put(key: String, value: String) = sp.edit().putString(key, value).apply()

    fun bool(key: String, def: Boolean = false): Boolean = sp.getBoolean(key, def)
    fun put(key: String, value: Boolean) = sp.edit().putBoolean(key, value).apply()

    fun int(key: String, def: Int = 0): Int = sp.getInt(key, def)
    fun put(key: String, value: Int) = sp.edit().putInt(key, value).apply()

    fun remove(key: String) = sp.edit().remove(key).apply()
}
