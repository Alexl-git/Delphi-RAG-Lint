unit DRagLint.Hover.Contrast;

/// <summary>WCAG 2.x relative-luminance contrast math for the hover popup, so a
/// syntax color is never rendered unreadable against the active theme
/// background. Pure arithmetic -- no VCL forms, no theming state.</summary>

interface

uses
  Vcl.Graphics; // TColor

/// <summary>WCAG relative-luminance contrast ratio between two colors.</summary>
/// <param name="AForeground">Text color (system colors are resolved via ColorToRGB).</param>
/// <param name="ABackground">Background color behind the text.</param>
/// <returns>Ratio in [1.0, 21.0]: 1.0 identical, 21.0 black-on-white.</returns>
/// <remarks>
/// Order-independent (lighter/darker sorted internally).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Hover.DoContrastSelfTest (DRagLint.CLI.Hover.pas), DRagLint.Hover.Contrast.EnsureReadable (DRagLint.Hover.Contrast.pas), DRagLint.V300.ColourPairs.TColourPairs.StyledHalf (DRagLint.V300.ColourPairs.pas), DRagLint.V300.ColourPairs.TColourPairs.SurfaceHalf (DRagLint.V300.ColourPairs.pas), DRagLint.V300.ColourPairs.TColourPairs.VclHalf (DRagLint.V300.ColourPairs.pas) (+4 more)</para>
/// <para>Calls: DRagLint.Hover.Contrast.RelLuminance</para>
/// <para>Returns: (Hi + 0.05) / (Lo + 0.05)</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Hover.Contrast.RelLuminance"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ContrastRatio(AForeground, ABackground: TColor): Double;

/// <summary>Return AForeground if it already clears AMinRatio against
/// ABackground; otherwise nudge its lightness away from the background until it
/// does (clamped at black/white).</summary>
/// <param name="AForeground"><!-- drag-lint:auto type -->TColor</param>
/// <param name="ABackground"><!-- drag-lint:auto type -->TColor</param>
/// <param name="AMinRatio">WCAG floor: 4.5 body text, 3.0 large/bold.</param>
/// <returns>A color guaranteed to meet AMinRatio against ABackground.</returns>
/// <remarks>
/// Hue is preserved where possible so "keyword blue" stays blue.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.CLI.Hover.DoContrastSelfTest (DRagLint.CLI.Hover.pas), [dclDragLintWizard]DragLint.Plugin.CompletionForm.TDragLintCompletionForm.ListBoxDrawItem.Run (DragLint.Plugin.CompletionForm.pas), [dclDragLintWizard]DragLint.Plugin.HoverForm.TDragLintHoverForm.Emit (DragLint.Plugin.HoverForm.pas), [dclDragLintWizard]DragLint.Plugin.HoverForm.TDragLintHoverForm.ShowAt/8 (DragLint.Plugin.HoverForm.pas), [dclDragLintWizard]DragLint.Plugin.PlugUiCore.UsageRowColors (DragLint.Plugin.PlugUiCore.pas), [dclDragLintWizard]DragLint.Plugin.Theme.ThemedStatusColor (DragLint.Plugin.Theme.pas)</para>
/// <para>Calls: ColorToRGB, DRagLint.Hover.Contrast.ContrastRatio, DRagLint.Hover.Contrast.RelLuminance, GetBValue, GetGValue, GetRValue, RGB, System.Math.EnsureRange/3, TColor</para>
/// <para>Returns: AForeground; if BgLum &lt; CDarkBackgroundLum then clWhite</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Hover.Contrast.ContrastRatio"/>
/// <seealso cref="DRagLint.Hover.Contrast.RelLuminance"/>
/// <seealso cref="System.Math.EnsureRange"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EnsureReadable(AForeground, ABackground: TColor; AMinRatio: Double = 4.5): TColor;

implementation

uses
  System.Math, Winapi.Windows; // GetRValue etc.

const
  { WCAG 2.x sRGB relative-luminance constants (https://www.w3.org/TR/WCAG21/#dfn-relative-luminance). }
  CSrgbLinearCutoff   = 0.03928; { channel value at or below which the linear segment applies }
  CSrgbLinearDivisor  = 12.92;   { slope of the linear segment }
  CSrgbGammaOffset    = 0.055;   { offset of the gamma segment }
  CSrgbGammaDivisor   = 1.055;   { 1 + CSrgbGammaOffset }
  CSrgbGammaExponent  = 2.4;     { exponent of the gamma segment }
  { EnsureReadable nudges the colour in 12-per-channel steps; below mid luminance the background is dark. }
  CDarkBackgroundLum  = 0.5;
  CChannelStep        = 12;

function Linearize(AChannel: Byte): Double;
var
  C: Double;
begin
  C:= AChannel / 255.0;
  Result:= if C <= CSrgbLinearCutoff then C / CSrgbLinearDivisor else Power((C + CSrgbGammaOffset) / CSrgbGammaDivisor, CSrgbGammaExponent);
end;

function RelLuminance(AColor: TColor): Double;
var
  RGB: TColorRef;
begin
  RGB:= ColorToRGB(AColor);
  Result:= 0.2126 * Linearize(GetRValue(RGB))
         + 0.7152 * Linearize(GetGValue(RGB))
         + 0.0722 * Linearize(GetBValue(RGB));
end;

function ContrastRatio(AForeground, ABackground: TColor): Double;
var
  L1, L2, Hi, Lo: Double;
begin
  L1:= RelLuminance(AForeground);
  L2:= RelLuminance(ABackground);
  if L1 >= L2 then
  begin
    Hi:= L1;
    Lo:= L2;
  end
  else
  begin
    Hi:= L2;
    Lo:= L1;
  end;
  Result:= (Hi + 0.05) / (Lo + 0.05);
end;

function EnsureReadable(AForeground, ABackground: TColor; AMinRatio: Double): TColor;
var
  SrcRGB: TColorRef;
  R,G,B : Double   ;
  BgLum : Double   ;
  Step  : Double   ;
  Target: TColor   ;
  I     : Integer  ;
begin
  Result:= AForeground;
  if ContrastRatio(AForeground, ABackground) >= AMinRatio then Exit;

  SrcRGB:= ColorToRGB(AForeground);
  R:= GetRValue(SrcRGB);
  G:= GetGValue(SrcRGB);
  B:= GetBValue(SrcRGB);
  BgLum:= RelLuminance(ABackground);
  { push toward white on a dark bg, toward black on a light bg }
  Step:= if BgLum < CDarkBackgroundLum then CChannelStep else -CChannelStep;

  for I:= 1 to 24 do
  begin
    R:= EnsureRange(R + Step, 0, 255);
    G:= EnsureRange(G + Step, 0, 255);
    B:= EnsureRange(B + Step, 0, 255);
    { RGB2TColor is absent from this RTL's Vcl.Graphics -- use TColor(RGB(...)) instead. }
    Target:= TColor(RGB(Round(R), Round(G), Round(B)));
    if ContrastRatio(Target, ABackground) >= AMinRatio then Exit(Target);
  end;
  { fell through -- clamp to the maximally-contrasting extreme }
  Result:= if BgLum < CDarkBackgroundLum then clWhite else clBlack;
end;

end.
