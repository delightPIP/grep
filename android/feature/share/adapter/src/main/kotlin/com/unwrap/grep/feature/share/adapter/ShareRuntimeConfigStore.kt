package com.unwrap.grep.feature.share.adapter

import android.content.Context

/**
 * 앱이 마지막으로 쓴 서버·인증 설정. 공유 받기 화면과 대기열 작업자는 앱 실행 값(intent extra)을 받지 못해,
 * 앱(`MainActivity`)이 시작할 때 저장해 둔 값을 읽는다.
 */
object ShareRuntimeConfigStore {
    private const val PREFS = "grep.share.config"

    fun save(context: Context, config: ShareRuntimeConfig) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString(KEY_API, config.apiBaseUrl)
            .putString(KEY_SUPABASE_URL, config.supabaseUrl)
            .putString(KEY_SUPABASE_ANON_KEY, config.supabaseAnonKey)
            .apply()
    }

    /** 앱을 한 번도 열지 않았으면 null. 그때는 로그인도 없으니 저장하지 않고 앱으로 안내한다. */
    fun load(context: Context): ShareRuntimeConfig? {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val api = prefs.getString(KEY_API, null) ?: return null
        return ShareRuntimeConfig(
            apiBaseUrl = api,
            supabaseUrl = prefs.getString(KEY_SUPABASE_URL, "").orEmpty(),
            supabaseAnonKey = prefs.getString(KEY_SUPABASE_ANON_KEY, "").orEmpty(),
        )
    }

    private const val KEY_API = "apiBaseUrl"
    private const val KEY_SUPABASE_URL = "supabaseUrl"
    private const val KEY_SUPABASE_ANON_KEY = "supabaseAnonKey"
}
