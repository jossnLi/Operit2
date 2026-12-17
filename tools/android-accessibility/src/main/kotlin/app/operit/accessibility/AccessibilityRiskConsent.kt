package app.operit.accessibility

import android.app.Activity
import android.app.Dialog
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.GradientDrawable
import android.text.Editable
import android.text.TextWatcher
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.Window
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

/** Records the provider's one-time, exact-text risk acknowledgment with one-tap copy/paste. */
class AccessibilityRiskConsent(private val activity: Activity) {
    private var dialog: Dialog? = null

    /** Requests the exact acknowledgment only until the user has confirmed it once. */
    fun request(complete: (Boolean) -> Unit) {
        val preferences = activity.getSharedPreferences("accessibility_risk_consent", Context.MODE_PRIVATE)
        if (preferences.getBoolean("accepted", false)) {
            complete(true)
            return
        }
        check(dialog == null) { "Accessibility risk acknowledgment is already open" }
        val chinese = activity.resources.configuration.locales[0].language == "zh"
        val phrase = if (chinese) CHINESE_ACKNOWLEDGMENT else ENGLISH_ACKNOWLEDGMENT
        val density = activity.resources.displayMetrics.density
        fun dp(value: Float): Int = (value * density).toInt()

        val bgColor = activity.getColor(R.color.provider_background)
        val surfaceColor = activity.getColor(R.color.provider_surface)
        val pillColor = activity.getColor(R.color.provider_pill)
        val textColor = activity.getColor(R.color.provider_text)
        val secondaryColor = activity.getColor(R.color.provider_secondary)
        val mutedColor = activity.getColor(R.color.provider_muted)
        val accentColor = activity.getColor(R.color.provider_primary)
        val okColor = activity.getColor(R.color.provider_success)
        val warnColor = activity.getColor(R.color.provider_pending)

        val root = LinearLayout(activity).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(20f), dp(20f), dp(20f), dp(18f))
            background = GradientDrawable().apply {
                cornerRadius = 22f * density
                setColor(bgColor)
            }
        }

        // 1. 顶部警告徽标 + 标题
        val headerBadge = LinearLayout(activity).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            addView(View(activity).apply {
                layoutParams = LinearLayout.LayoutParams(dp(7f), dp(7f))
                background = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(warnColor)
                }
            })
            addView(TextView(activity).apply {
                text = if (chinese) "安全与风险告知" else "Risk disclosure"
                textSize = 12.5f
                setTypeface(typeface, Typeface.BOLD)
                setTextColor(warnColor)
                setPadding(dp(7f), 0, 0, 0)
            })
        }
        root.addView(headerBadge)

        root.addView(TextView(activity).apply {
            text = if (chinese) "授权前，请确认以下风险" else "Understand the risks before continuing"
            textSize = 17.5f
            setTypeface(typeface, Typeface.BOLD)
            setTextColor(textColor)
            setPadding(0, dp(8f), 0, dp(12f))
        })

        // 2. 结构化风险要点卡片
        val riskCard = LinearLayout(activity).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14f), dp(12f), dp(14f), dp(12f))
            background = GradientDrawable().apply {
                cornerRadius = 14f * density
                setColor(surfaceColor)
            }
        }
        fun addRiskItem(contentText: String, topGap: Int) {
            riskCard.addView(LinearLayout(activity).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, topGap, 0, 0)
                addView(View(activity).apply {
                    layoutParams = LinearLayout.LayoutParams(dp(5f), dp(5f)).apply {
                        topMargin = dp(7f)
                    }
                    background = GradientDrawable().apply {
                        shape = GradientDrawable.OVAL
                        setColor(warnColor)
                    }
                })
                addView(TextView(activity).apply {
                    text = contentText
                    textSize = 12.5f
                    setTextColor(secondaryColor)
                    setLineSpacing(2f * density, 1f)
                    setPadding(dp(8f), 0, 0, 0)
                })
            })
        }
        addRiskItem(
            if (chinese) "无障碍服务可读取屏幕界面内容并模拟点击与输入。"
            else "Accessibility can read screen content and perform taps and text input.",
            0,
        )
        addRiskItem(
            if (chinese) "部分第三方应用可能检测此服务并限制或封禁账号。"
            else "Some third-party apps may detect this service and restrict or ban accounts.",
            dp(8f),
        )
        root.addView(riskCard)

        // 3. 声明与一键复制卡片
        root.addView(TextView(activity).apply {
            text = if (chinese) "确认以下声明后方可继续（支持一键复制粘贴）："
            else "Confirm the statement below to continue (copy & paste supported):"
            textSize = 12f
            setTextColor(secondaryColor)
            setPadding(0, dp(14f), 0, dp(6f))
        })

        lateinit var copyButton: TextView
        val phraseCard = LinearLayout(activity).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12f), dp(10f), dp(10f), dp(10f))
            background = GradientDrawable().apply {
                cornerRadius = 12f * density
                setColor(surfaceColor)
            }
            addView(TextView(activity).apply {
                layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
                text = phrase
                textSize = 13f
                setTypeface(typeface, Typeface.BOLD)
                setTextColor(textColor)
                setTextIsSelectable(true)
            })
            copyButton = TextView(activity).apply {
                text = if (chinese) "复制" else "Copy"
                textSize = 12f
                setTypeface(typeface, Typeface.BOLD)
                setTextColor(accentColor)
                gravity = Gravity.CENTER
                setPadding(dp(10f), dp(6f), dp(10f), dp(6f))
                layoutParams = LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT,
                    ViewGroup.LayoutParams.WRAP_CONTENT,
                ).apply { marginStart = dp(8f) }
                background = GradientDrawable().apply {
                    cornerRadius = 8f * density
                    setColor(bgColor)
                }
            }
            addView(copyButton)
        }
        root.addView(phraseCard)

        // 4. 输入框 + 一键粘贴按钮 + 匹配对勾
        val inputRow = LinearLayout(activity).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12f), dp(4f), dp(10f), dp(4f))
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(8f) }
        }
        val inputNormalBg = GradientDrawable().apply {
            cornerRadius = 12f * density
            setColor(pillColor)
        }
        val inputMatchedBg = GradientDrawable().apply {
            cornerRadius = 12f * density
            setColor(surfaceColor)
            setStroke(dp(1.5f), okColor)
        }
        inputRow.background = inputNormalBg

        val input = EditText(activity).apply {
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
            hint = if (chinese) "在此输入或粘贴上方确认语..." else "Enter or paste the statement..."
            setHintTextColor(mutedColor)
            setTextColor(textColor)
            textSize = 13f
            minLines = 1
            maxLines = 4
            background = null
            setPadding(0, dp(8f), dp(6f), dp(8f))
        }
        val pasteButton = TextView(activity).apply {
            text = if (chinese) "粘贴" else "Paste"
            textSize = 12f
            setTypeface(typeface, Typeface.BOLD)
            setTextColor(accentColor)
            gravity = Gravity.CENTER
            setPadding(dp(10f), dp(6f), dp(10f), dp(6f))
            background = GradientDrawable().apply {
                cornerRadius = 8f * density
                setColor(bgColor)
            }
        }
        val matchCheck = TextView(activity).apply {
            text = "✓"
            textSize = 15f
            setTypeface(typeface, Typeface.BOLD)
            setTextColor(okColor)
            visibility = View.GONE
            setPadding(dp(6f), 0, dp(4f), 0)
        }
        inputRow.addView(input)
        inputRow.addView(pasteButton)
        inputRow.addView(matchCheck)
        root.addView(inputRow)

        // 5. 底部双按钮
        val buttonRow = LinearLayout(activity).apply {
            orientation = LinearLayout.HORIZONTAL
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(16f) }
        }
        val cancelBtn = Button(activity).apply {
            layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, dp(44f))
            text = if (chinese) "暂不开启" else "Not now"
            textSize = 13.5f
            isAllCaps = false
            setTextColor(textColor)
            stateListAnimator = null
            setPadding(dp(18f), 0, dp(18f), 0)
            background = GradientDrawable().apply {
                cornerRadius = 12f * density
                setColor(pillColor)
            }
        }
        val confirmDisabledBg = GradientDrawable().apply {
            cornerRadius = 12f * density
            setColor(pillColor)
        }
        val confirmEnabledBg = GradientDrawable().apply {
            cornerRadius = 12f * density
            setColor(accentColor)
        }
        val confirmBtn = Button(activity).apply {
            layoutParams = LinearLayout.LayoutParams(0, dp(44f), 1f).apply { marginStart = dp(8f) }
            text = if (chinese) "继续授权" else "Continue"
            textSize = 14f
            setTypeface(typeface, Typeface.BOLD)
            isAllCaps = false
            isEnabled = false
            setTextColor(mutedColor)
            stateListAnimator = null
            background = confirmDisabledBg
        }
        buttonRow.addView(cancelBtn)
        buttonRow.addView(confirmBtn)
        root.addView(buttonRow)

        fun syncMatchState() {
            val matched = matches(input.text.toString(), phrase)
            confirmBtn.isEnabled = matched
            confirmBtn.setTextColor(if (matched) Color.WHITE else mutedColor)
            confirmBtn.background = if (matched) confirmEnabledBg else confirmDisabledBg
            inputRow.background = if (matched) inputMatchedBg else inputNormalBg
            pasteButton.visibility = if (matched) View.GONE else View.VISIBLE
            matchCheck.visibility = if (matched) View.VISIBLE else View.GONE
        }

        copyButton.setOnClickListener {
            val clipboard = activity.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
            clipboard?.setPrimaryClip(ClipData.newPlainText("Caelum Risk Acknowledgment", phrase))
            copyButton.text = if (chinese) "已复制" else "Copied"
            copyButton.setTextColor(okColor)
        }

        pasteButton.setOnClickListener {
            val clipboard = activity.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
            val clipText = clipboard?.primaryClip?.getItemAt(0)?.coerceToText(activity)?.toString()
            if (!clipText.isNullOrEmpty()) {
                input.setText(clipText)
                input.setSelection(input.text.length)
            }
        }

        input.addTextChangedListener(object : TextWatcher {
            override fun onTextChanged(text: CharSequence?, start: Int, before: Int, count: Int) = syncMatchState()
            override fun beforeTextChanged(text: CharSequence?, start: Int, count: Int, after: Int) = Unit
            override fun afterTextChanged(text: Editable?) = Unit
        })

        var accepted = false
        val prompt = Dialog(activity).apply {
            requestWindowFeature(Window.FEATURE_NO_TITLE)
            setContentView(ScrollView(activity).apply { addView(root) })
            window?.setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
            window?.setLayout(
                minOf((activity.resources.displayMetrics.widthPixels * 0.92f).toInt(), dp(420f)),
                ViewGroup.LayoutParams.WRAP_CONTENT,
            )
            window?.setGravity(Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL)
            window?.attributes = window?.attributes?.apply { y = dp(14f) }
        }
        cancelBtn.setOnClickListener { prompt.dismiss() }
        confirmBtn.setOnClickListener {
            accepted = matches(input.text.toString(), phrase)
            if (accepted) {
                preferences.edit().putBoolean("accepted", true).apply()
                prompt.dismiss()
            }
        }
        prompt.setOnDismissListener {
            dialog = null
            complete(accepted)
        }
        dialog = prompt
        prompt.show()
    }

    /** Dismisses an outstanding acknowledgment when its Activity owner is released. */
    fun release() {
        dialog?.dismiss()
    }

    companion object {
        const val CHINESE_ACKNOWLEDGMENT = "我已明确并知晓无障碍权限导致的其他应用封号、限制账号功能风险，并后果自己承担"
        const val ENGLISH_ACKNOWLEDGMENT = "I understand and acknowledge the risks of account bans and restricted account functions caused by accessibility permissions, and I bear the consequences myself"

        /** Compares the complete input without trimming, normalizing or ignoring case. */
        fun matches(input: String, expected: String): Boolean = input == expected
    }
}
