unit DLT.V220aidesc5.Facts2;

/// <summary>dl-chart-facts/2: the deferred fields of the facts packet (zones, per-node certainty, call-site lines), built in process from a
/// hand-written DOT; the end-to-end packet of a real ask is pinned by the v220aidesc1 goldens.</summary>
/// <remarks>No model call: PrivacyLeaks is the AI layer's pure guard. Category v220aidesc5.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The /2 fields of the facts packet.</summary>
  [TestFixture]
  [Category('v220aidesc5')]
  TDLV220Facts2Test = class
  public
    /// <summary>Zones are the project-relative directories of the listed nodes (z1.. nearest first); a node reached only by by-name edges is certainty by-name.</summary>
    [Test] procedure ZonesAndCertaintyFromTheChart;
    /// <summary>A calls edge carries the site the lookup gives (caller's file, line); an unknown pair carries none; a non-calls question never asks.</summary>
    [Test] procedure SiteLinesComeFromTheLookup;
    /// <summary>The AI privacy guard accepts a packet with sites and zones, and finds a planted absolute site file.</summary>
    [Test] procedure PrivacyGuardHoldsOnSites;
    /// <summary>aiDescribe.maxFactsBytes defaults to 128 KiB, overrides it from settings.json, and ignores a non-positive value.</summary>
    [Test] procedure FactsByteCapSettingOverridesTheDefault;
    /// <summary>The cap travels from the verb args into the ask command (FactsMaxBytes), and only when set.</summary>
    [Test] procedure FactsByteCapReachesTheAskCommand;
    /// <summary>The validator accepts a /2 packet and rejects a /1 or schema-less one naming the schema.</summary>
    [Test] procedure ValidatorChecksTheSchemaId;
  end;

implementation

uses
  DLT.Temp,
  System.SysUtils,
  System.IOUtils,
  DRagLint.Ai.Describe,
  DRagLint.Charts.AskVerb,
  DRagLint.Charts.Facts;

const
  CAP_DEFAULT = 131072;
  CAP_CUSTOM = 262144;
  SITE_LINE = 42;
  ANY_LINE = 7;

{ three nodes in two folders: X.R (a, the target) <- Y.R (b) solid, Y.R <- Z.R (a) by-name }
function TwoZoneDot: string;
begin
  var SB:= TStringBuilder.Create;
  try
    SB.Append('digraph g {').Append(#10);
    var Rows: TArray<TArray<string>>:= [['n1', 'a%5CX', 'X'], ['n2', 'b%5CY', 'Y'], ['n3', 'a%5CZ', 'Z']];
    for var Row in Rows do
      SB.Append(Format('  %s [label=<<TABLE><TR><TD PORT="p1" HREF="draglint://open?file=C%%3A%%5Cp%%5Csrc%%5C%s.pas&amp;line=3" TITLE="%s.R  --  %s.pas:3"><FONT>R</FONT></TD></TR></TABLE>>];'#10,
        [Row[0], Row[1], Row[2], Row[2]]));
    SB.Append('  n2:p1 -> n1:p1;'#10'  n3:p1 -> n2:p1 [style=dashed];'#10'}'#10);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

procedure TDLV220Facts2Test.ZonesAndCertaintyFromTheChart;
begin
  var Inp:= Default(TFactsInput);
  Inp.Question:= 'who-calls';
  Inp.Target:= 'X.R';
  Inp.DotText:= TwoZoneDot;
  var F:= BuildFactsJson(Inp);
  Assert.Contains(F, '"counts": {"nodes": 3, "edges": 2, "shown": 3, "hidden": 0, "zones": 2}');
  Assert.Contains(F, '{"id": "z1", "label": "a", "kind": "directory"}');
  Assert.Contains(F, '{"id": "z2", "label": "b", "kind": "directory"}');
  Assert.Contains(F, '"qname": "X.R", "kind": "", "unit": "X", "zone": "z1", "file": "a/X.pas", "line": 3, "hop": 0, "certainty": "resolved"');
  Assert.Contains(F, '"qname": "Y.R", "kind": "", "unit": "Y", "zone": "z2", "file": "b/Y.pas", "line": 3, "hop": 1, "certainty": "resolved"');
  Assert.Contains(F, '"qname": "Z.R", "kind": "", "unit": "Z", "zone": "z1", "file": "a/Z.pas", "line": 3, "hop": 2, "certainty": "by-name"');
  Assert.IsFalse(F.Contains('"site"'), 'no lookup, so no site');
end;

procedure TDLV220Facts2Test.SiteLinesComeFromTheLookup;
begin
  var Asked: Integer:= 0;
  var Inp:= Default(TFactsInput);
  Inp.Question:= 'who-calls';
  Inp.Target:= 'X.R';
  Inp.DotText:= TwoZoneDot;
  Inp.SiteOf:=
    function(const pCaller, pCallee: string): Integer
    begin
      Inc(Asked);
      Result:= if (pCaller = 'Y.R') and (pCallee = 'X.R') then SITE_LINE else 0;
    end;
  var F:= BuildFactsJson(Inp);
  Assert.Contains(F, '{"from": "n1", "to": "n0", "kind": "calls", "site": {"file": "b/Y.pas", "line": 42}, "grade": "resolved"}');
  Assert.Contains(F, '{"from": "n2", "to": "n1", "kind": "calls", "grade": "by-name"}');
  Assert.AreEqual(2, Asked, 'every calls edge asks once');
  // control: a question whose arrows are not calls never asks, and carries no site
  Asked:= 0;
  Inp.Question:= 'who-writes';
  F:= BuildFactsJson(Inp);
  Assert.AreEqual(0, Asked, 'a writes edge has no call site');
  Assert.IsFalse(F.Contains('"site"'), 'no site on a writes edge');
end;

procedure TDLV220Facts2Test.PrivacyGuardHoldsOnSites;
begin
  var Inp:= Default(TFactsInput);
  Inp.Question:= 'who-calls';
  Inp.Target:= 'X.R';
  Inp.DotText:= TwoZoneDot;
  Inp.SiteOf:=
    function(const pCaller, pCallee: string): Integer
    begin
      Result:= ANY_LINE;
    end;
  var F:= BuildFactsJson(Inp);
  Assert.Contains(F, '"site": {"file": "b/Y.pas", "line": 7}');
  Assert.IsTrue(Length(PrivacyLeaks(F)) = 0, 'a clean packet with sites: ' + F);
  var Planted:= F.Replace('"file": "b/Y.pas", "line": 7', '"file": "C:\\Users\\x\\Y.pas", "line": 7');
  Assert.IsTrue(Length(PrivacyLeaks(Planted)) > 0, 'control: a planted absolute site file is found');
end;


procedure TDLV220Facts2Test.FactsByteCapSettingOverridesTheDefault;
begin
  var Err: string;
  Assert.AreEqual(CAP_DEFAULT, DefaultAiDescribeSettings.MaxFactsBytes, 'default is 128 KiB');
  var Path:= TPath.Combine(TDLTemp.NewTestDir('v220aidesc5', 'facts2'), 'dl-v220aidesccap-' + TGuid.NewGuid.ToString + '.json');
  try
    TFile.WriteAllText(Path, '{"aiDescribe": {"maxFactsBytes": 262144}}');
    Assert.AreEqual(CAP_CUSTOM, LoadAiDescribeSettings(Path, Err).MaxFactsBytes, 'the setting overrides the default');
    // control: a non-positive value is ignored, a settings file without the key keeps the default
    TFile.WriteAllText(Path, '{"aiDescribe": {"maxFactsBytes": 0}}');
    Assert.AreEqual(CAP_DEFAULT, LoadAiDescribeSettings(Path, Err).MaxFactsBytes, 'zero keeps the default');
    TFile.WriteAllText(Path, '{"aiDescribe": {"enabled": true}}');
    Assert.AreEqual(CAP_DEFAULT, LoadAiDescribeSettings(Path, Err).MaxFactsBytes, 'absent keeps the default');
  finally
    TFile.Delete(Path);
  end;
end;

procedure TDLV220Facts2Test.FactsByteCapReachesTheAskCommand;
begin
  var A:= Default(TAskVerbArgs);
  A.Question:= 'who-calls';
  A.Target:= 'X.R';
  Assert.AreEqual('', AskCommandOf(A).Get('FactsMaxBytes'), 'unset: not sent');
  A.FactsMaxBytes:= CAP_CUSTOM;
  Assert.AreEqual(IntToStr(CAP_CUSTOM), AskCommandOf(A).Get('FactsMaxBytes'), 'set: sent');
end;

procedure TDLV220Facts2Test.ValidatorChecksTheSchemaId;
const
  PACKET = '{"schema": "%s", "nodes": [{"id": "n0", "qname": "A.Leaf"}]}';
  ANSWER = 'A.Leaf is the target [n0].';
begin
  Assert.IsTrue(ValidateDescription(ANSWER, Format(PACKET, [FACTS_SCHEMA])).Ok, 'control: the current schema passes');
  var Old:= ValidateDescription(ANSWER, Format(PACKET, ['dl-chart-facts/1']));
  Assert.IsFalse(Old.Ok, 'a /1 packet is rejected');
  Assert.Contains(Old.Reason, 'dl-chart-facts/1');
  Assert.IsFalse(ValidateDescription(ANSWER, '{"nodes": [{"id": "n0", "qname": "A.Leaf"}]}').Ok, 'no schema is rejected');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220Facts2Test);

end.