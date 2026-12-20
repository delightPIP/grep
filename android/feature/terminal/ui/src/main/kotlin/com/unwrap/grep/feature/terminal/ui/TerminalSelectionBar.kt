package com.unwrap.grep.feature.terminal.ui

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** 고르기 중 선택 줄(U14-B-06, MOB-001): 선택 칩 눌러 빼기, `묶음 _`, `모두 해제`, `넘기기 N건`. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun SelectionBar(
    selection: List<TerminalItemRefUi>,
    onHandoff: () -> Unit,
    onUnpick: (Int) -> Unit = {},
    onStageBundle: () -> Unit = {},
    onClear: () -> Unit = {},
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(SurfaceRaisedColor)
            .testTag(TerminalTags.SELECTION_BAR),
    ) {
        HorizontalDivider(thickness = 1.dp, color = LineColor)
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 12.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            FlowRow(
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Text(
                    text = "선택 ${selection.size}",
                    color = CommandColor,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.padding(top = 8.dp, end = 4.dp),
                )
                selection.forEach { ref ->
                    OutlinedButton(
                        onClick = { onUnpick(ref.number) },
                        shape = RoundedCornerShape(4.dp),
                        border = BorderStroke(1.dp, LineColor),
                        contentPadding = PaddingValues(horizontal = 8.dp, vertical = 0.dp),
                        colors = ButtonDefaults.outlinedButtonColors(
                            containerColor = SurfaceColor,
                            contentColor = InkColor,
                        ),
                        modifier = Modifier
                            .heightIn(min = 36.dp)
                            .testTag("selectionChip_${ref.number}"),
                    ) {
                        Text(
                            text = "${ref.tag} ×",
                            fontFamily = FontFamily.Monospace,
                            fontSize = 12.sp,
                        )
                    }
                }
            }
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Button(
                    onClick = onHandoff,
                    shape = RoundedCornerShape(4.dp),
                    colors = ButtonDefaults.buttonColors(
                        containerColor = PromptColor,
                        contentColor = Color(0xFF0B0D10),
                    ),
                    modifier = Modifier
                        .weight(1f)
                        .heightIn(min = 44.dp)
                        .testTag(TerminalTags.HANDOFF_BUTTON),
                ) {
                    Text(
                        text = "넘기기 ${selection.size}건",
                        fontFamily = FontFamily.Monospace,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                    )
                }
                OutlinedButton(
                    onClick = onStageBundle,
                    shape = RoundedCornerShape(4.dp),
                    border = BorderStroke(1.dp, LineColor),
                    contentPadding = PaddingValues(horizontal = 10.dp, vertical = 0.dp),
                    colors = ButtonDefaults.outlinedButtonColors(
                        containerColor = SurfaceColor,
                        contentColor = CommandColor,
                    ),
                    modifier = Modifier
                        .heightIn(min = 44.dp)
                        .testTag("selectionBundleButton"),
                ) {
                    Text(
                        text = "묶음 _",
                        fontFamily = FontFamily.Monospace,
                        fontSize = 13.sp,
                        fontWeight = FontWeight.Bold,
                    )
                }
                OutlinedButton(
                    onClick = onClear,
                    shape = RoundedCornerShape(4.dp),
                    border = BorderStroke(1.dp, LineColor),
                    contentPadding = PaddingValues(horizontal = 10.dp, vertical = 0.dp),
                    colors = ButtonDefaults.outlinedButtonColors(
                        containerColor = SurfaceColor,
                        contentColor = InkMutedColor,
                    ),
                    modifier = Modifier
                        .heightIn(min = 44.dp)
                        .testTag("selectionClearButton"),
                ) {
                    Text(
                        text = "모두 해제",
                        fontFamily = FontFamily.Monospace,
                        fontSize = 13.sp,
                    )
                }
            }
        }
    }
}
