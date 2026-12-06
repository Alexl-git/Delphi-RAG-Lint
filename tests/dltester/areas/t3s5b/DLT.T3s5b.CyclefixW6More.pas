unit DLT.T3s5b.CyclefixW6More;

/// <summary>Twin of run_cyclefix_w6_more.ps1 (lane CYCC, the W6 items w6_rest left open): C6 declaration block headers (c6d indented, c6e same-line form), C2 duplicate-identifier on R2 (c2d reused interface, c2e suffix, c2f reused getter, controls c2g / c2h), C7 indexed property (c7i), the refusal label (lbl) and Part B base class (b4f).</summary>
/// <remarks>PARTIAL: 56 of the runner's checks, one test per Check line, the sections c6 c2 c7i lbl b4f (the runner's -Only '^(c6|c2|c7i|lbl|b4f)$' without RAD Studio). NOT twinned (they build with dcc / msbuild): the "followed copy builds" check of every accepted case (8), na (the --fix dry run builds the shadow tree) and rsv (3). `cycles --plan` runs against the ONE scratch copy of the platform library DB (DLT.T3s5b.Common TT3s5bLib); every engine call is a spawned hermetic engine; the follower runs in a pwsh child; every write lands in a TC4Fx scratch copy of tests\fixtures\cyclefix. Without the platform library DB every test passes as SKIP. Category t3s5b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_w6_more.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s5b')]
  TDLT3s5bCyclefixW6MoreTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CyclefixW6MoreCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s5.Common,
  DLT.T3s5b.Common;

const
  LF = #10;
  CRLF = #13#10;
  /// <summary>The constructor implementation line of DemoGagePort.pas the getter edits insert before.</summary>
  CtorLine = 'constructor TDemoGagePort.Create(pOwner: TComponent);';
  /// <summary>The field line of DemoGagePort.pas the member edits extend.</summary>
  FieldLine = '    FLastGage: Integer;';
  /// <summary>The three units of tiebreak (every candidate edge moves a global out of one of them).</summary>
  TieUnits: array[0..2] of string = ('TieA.pas', 'TieB.pas', 'TieC.pas');

type
  /// <summary>The run state of one script run.</summary>
  TW6More = class(TW6Script)
  strict private
    function Tie(const pTag: string; const pEdit: TProc<string>): TW6Plan;
    function R2(const pTag: string; const pEdit: TProc<string>): TW6Plan;
    procedure Accepted(const pTag: string; const pPl: TW6Plan; const pKind: string);
    function TieText(const pRoot: string): string;
    procedure RunC6;
    procedure RunC2;
    procedure RunC7iLblB4f;
  public
    procedure Run; override;
  end;

/// <summary>Regex.Replace with an evaluator over every match (the runners' scriptblock form).</summary>
function RxReplace(const pText, pPattern: string; const pFn: TFunc<TMatch, string>): string;
begin
  Result:= '';
  var Last: Integer:= 0;
  for var M: TMatch in TRegEx.Matches(pText, pPattern) do
  begin
    Result:= Result + pText.Substring(Last, M.Index - 1 - Last) + pFn(M);
    Last:= M.Index - 1 + M.Length;
  end;
  Result:= Result + pText.Substring(Last);
end;

/// <summary>The runners' $indentAll over TieA / TieB / TieC: every `type` / `var` block header gets pHeaderPad, its declarations pDeclPad.</summary>
procedure IndentAll(const pRoot, pHeaderPad, pDeclPad: string);
begin
  for var U: string in TieUnits do
  begin
    var F: string:= TPath.Combine(pRoot, U);
    var T: string:= RxReplace(TFile.ReadAllText(F, TEncoding.ASCII), '(?m)^(type|var)\r\n((?:  .*\r\n)+)',
      function(pM: TMatch): string
      begin
        var Decls: TArray<string>:= nil;
        for var L: string in pM.Groups[2].Value.Split([CRLF]) do
          if L <> '' then
            Decls:= Decls + [pDeclPad + L];
        Result:= pHeaderPad + pM.Groups[1].Value + CRLF + string.Join(CRLF, Decls) + CRLF;
      end);
    TT3s5bTx.SetText(F, T);
  end;
end;

/// <summary>The runners' $sameLineAll: the first declaration of every block moves onto its keyword line (its doc line dropped), led by pLead (a format of the name).</summary>
procedure SameLineAll(const pRoot, pLead: string);
begin
  for var U: string in TieUnits do
  begin
    var F: string:= TPath.Combine(pRoot, U);
    var T: string:= RxReplace(TFile.ReadAllText(F, TEncoding.ASCII), '(?m)^(type|var)\r\n  ///.*\r\n  (\w+)',
      function(pM: TMatch): string
      begin
        Result:= pM.Groups[1].Value + ' ' + Format(pLead, [pM.Groups[2].Value]) + pM.Groups[2].Value;
      end);
    TT3s5bTx.SetText(F, T);
  end;
end;

/// <summary>The runners' $getLog: the class gets pDecl (a GetLog), the property Log reads pProp, the body goes before the constructor.</summary>
procedure GetLogEdit(const pRoot, pDecl, pProp: string);
begin
  var G: string:= TPath.Combine(pRoot, 'DemoGagePort.pas');
  TT3s5bTx.EditFile(G, FieldLine, FieldLine + LF + '    ' + pDecl);
  TT3s5bTx.EditFile(G, '    property Log: TStrings read FLog;', '    property Log: TStrings read ' + pProp + ';');
  TT3s5bTx.EditFile(G, CtorLine, 'function TDemoGagePort.' + TRegEx.Replace(pDecl, '^function ', '', [roIgnoreCase]) + LF + 'begin' + LF + '  Result := FLog;' + LF + 'end;' + LF + LF + CtorLine);
end;

/// <summary>The runners' $indexed: an indexed property Lines (getter GetLine, tail pPropTail) and a use line in DemoUIConnect.</summary>
procedure IndexedEdit(const pRoot, pPropTail, pUse: string);
begin
  var G: string:= TPath.Combine(pRoot, 'DemoGagePort.pas');
  TT3s5bTx.EditFile(G, FieldLine, FieldLine + LF + '    function GetLine(pIndex: Integer): string;');
  TT3s5bTx.EditFile(G, '    property LastGage: Integer read FLastGage;', '    property LastGage: Integer read FLastGage;' + LF +
    '    /// <summary>One log line.</summary>' + LF + '    property Lines[pIndex: Integer]: string read GetLine' + pPropTail + ';');
  TT3s5bTx.EditFile(G, CtorLine, 'function TDemoGagePort.GetLine(pIndex: Integer): string;' + LF + 'begin' + LF + '  Result := FLog[pIndex];' + LF + 'end;' + LF + LF + CtorLine);
  TT3s5bTx.EditFile(TPath.Combine(pRoot, 'DemoUIConnect.pas'), '    Log.Add(Format(''gage now %d'', [LastGage]));',
    '    Log.Add(Format(''gage now %d'', [LastGage]));' + LF + pUse);
end;

function TW6More.Tie(const pTag: string; const pEdit: TProc<string>): TW6Plan;
begin
  Result:= FW.Plan('tiebreak', 'TieBreak.dproj', pTag, pEdit);
end;

function TW6More.R2(const pTag: string; const pEdit: TProc<string>): TW6Plan;
begin
  Result:= FW.Plan('r2extend', 'R2Extend.dproj', pTag, pEdit);
end;

procedure TW6More.Accepted(const pTag: string; const pPl: TW6Plan; const pKind: string);
begin
  FW.Mechanical(pTag, pPl, pKind);
  FW.FollowedCheck(pTag + ' followed (exit 0) and no cycle remains', FW.FollowAndCycles(pPl, pTag));
end;

function TW6More.TieText(const pRoot: string): string;
begin
  var Parts: TArray<string>:= nil;
  for var U: string in TieUnits do
    if TFile.Exists(TPath.Combine(pRoot, U)) then
      Parts:= Parts + [TT3s5.ReadText(TPath.Combine(pRoot, U))];
  Result:= string.Join(LF, Parts);
end;

procedure TW6More.RunC6;
begin
  // (c6d) an indented type / var header
  var C6d: TW6Plan:= Tie('c6d-indent',
    procedure(pRoot: string)
    begin
      IndentAll(pRoot, '  ', '  ');
    end);
  Accepted('c6d-indent', C6d, 'manual-edit');
  FRec.Add('c6d-indent the plan names no unrecognised block', not C6d.Text.Contains('was not recognised'));
  var C6dBad: TW6Plan:= Tie('c6d-same',
    procedure(pRoot: string)
    begin
      IndentAll(pRoot, '  ', '');
    end);
  FRec.Add('c6d-same (header at the declarations'' indent) still not recognised',
    (not SameText(C6dBad.Verdict, 'mechanical')) and C6dBad.Text.Contains('was not recognised'), C6dBad.Detail);
  // (c6e) the same-line form `var X: T = v;` / `type TX = ...`
  var C6e: TW6Plan:= Tie('c6e-sameline',
    procedure(pRoot: string)
    begin
      SameLineAll(pRoot, '');
    end);
  Accepted('c6e-sameline', C6e, 'manual-edit');
  FRec.Add('c6e-sameline the leaf declares the moved global under its own keyword line',
    C4Rx(C6e.Text, '(?m)^(var|type)\r?\n  (GTie\w+: Integer = \d;|TTieARec = record)'));
  FRec.Add('c6e-sameline no unit keeps an emptied keyword line',
    not C4Rx(TieText(C6e.Root), '(?m)^(var|type)\s*\r?\n\s*\r?\n(/// <summary>Prints|procedure)'));
  var C6eKeep: TW6Plan:= Tie('c6e-keep',
    procedure(pRoot: string)
    begin
      SameLineAll(pRoot, '');
      for var U: string in TieUnits do
      begin
        var F: string:= TPath.Combine(pRoot, U);
        var Stay: string:= '  /// <summary>Stays.</summary>' + CRLF + '  G' + ChangeFileExt(U, '') + 'Stay: Integer = 4;' + CRLF + CRLF;
        // the runner's zero-width Replace((?m)^(?=/// <summary>Prints), $stay, 1): insert before the first such line
        var T: string:= TFile.ReadAllText(F, TEncoding.ASCII);
        var M: TMatch:= TRegEx.Match(T, '(?m)^/// <summary>Prints');
        if M.Success then
          T:= T.Insert(M.Index - 1, Stay);
        TT3s5bTx.SetText(F, T);
      end;
    end);
  Accepted('c6e-keep', C6eKeep, 'manual-edit');
  FRec.Add('c6e-keep a keyword line stays above the global that remains',
    C4Rx(TieText(C6eKeep.Root), '(?m)^var\r?\n(\s*\r?\n)?  /// <summary>Stays.</summary>'));
  var C6eBad: TW6Plan:= Tie('c6e-two',
    procedure(pRoot: string)
    begin
      SameLineAll(pRoot, '%sX: Integer; ');
    end);
  FRec.Add('c6e-two (two declarations on the keyword line) still refused',
    (not SameText(C6eBad.Verdict, 'mechanical')) and C6eBad.Text.Contains('was not recognised'), C6eBad.Detail);
end;

procedure TW6More.RunC2;
begin
  // (c2d) R2: the leaf already declares the very interface the plan emits
  var Clean: TW6Plan:= R2('c2-clean', nil);
  var Iface: string:= TRegEx.Match(Clean.Text, '(?ms)^  IDemoGagePortSurface = interface\r?\n.*?^  end;').Value;
  FRec.Add('c2-clean the plan emits IDemoGagePortSurface (the text c2d copies)', Iface <> '');
  var C2d: TW6Plan:= R2('c2d-same',
    procedure(pRoot: string)
    begin
      var F: string:= TPath.Combine(pRoot, 'DemoGagePort.Untangle.pas');
      TT3s5bTx.EditFile(F, 'interface' + LF + LF + 'type', 'interface' + LF + LF + 'uses' + LF + '  System.Classes;' + LF + LF + 'type');
      TT3s5bTx.EditFile(F, '  TDemoGageUnit = (guMillimetre, guInch);', '  TDemoGageUnit = (guMillimetre, guInch);' + LF + LF + '  /// <summary>Declared already.</summary>' + LF + Iface);
    end);
  Accepted('c2d-same', C2d, 'duplicate-identifier');
  FRec.Add('c2d-same the plan says the interface is reused', C2d.Text.Contains('already declares the interface `IDemoGagePortSurface`'));
  FRec.Add('c2d-same the leaf still declares it exactly once',
    C4Cnt(TT3s5.ReadText(TPath.Combine(C2d.Root, 'DemoGagePort.Untangle.pas')), 'IDemoGagePortSurface = interface') = 1);
  // (c2e) R2: the leaf declares I<Class>Surface differently -> the lowest free suffix
  var C2e: TW6Plan:= R2('c2e-diff',
    procedure(pRoot: string)
    begin
      TT3s5bTx.EditFile(TPath.Combine(pRoot, 'DemoGagePort.Untangle.pas'), '  TDemoGageUnit = (guMillimetre, guInch);', '  TDemoGageUnit = (guMillimetre, guInch);' + LF + LF +
        '  /// <summary>Another interface of that name.</summary>' + LF + '  IDemoGagePortSurface = interface' + LF + '  end;');
    end);
  Accepted('c2e-diff', C2e, 'duplicate-identifier');
  var GpE: string:= TT3s5.ReadText(TPath.Combine(C2e.Root, 'DemoGagePort.pas'));
  var UiE: string:= TT3s5.ReadText(TPath.Combine(C2e.Root, 'DemoUIConnect.pas'));
  FRec.Add('c2e-diff IDemoGagePortSurface2 is declared, implemented and cast to', C2e.Text.Contains('  IDemoGagePortSurface2 = interface') and
    GpE.Contains('class(TComponent, IDemoGagePortSurface2)') and UiE.Contains('as IDemoGagePortSurface2'));
  // (c2f) R2: the class has Get<M> already, exactly `function GetLog: TStrings;`, read by the property
  var C2f: TW6Plan:= R2('c2f-getter',
    procedure(pRoot: string)
    begin
      GetLogEdit(pRoot, 'function GetLog: TStrings;', 'GetLog');
    end);
  Accepted('c2f-getter', C2f, 'duplicate-identifier');
  var GpF: string:= TT3s5.ReadText(TPath.Combine(C2f.Root, 'DemoGagePort.pas'));
  FRec.Add('c2f-getter the class keeps ONE GetLog (declaration and body), GetLastGage is added',
    (C4Cnt(GpF, '(?m)^\s*function (TDemoGagePort\.)?GetLog\b') = 2) and GpF.Contains('function TDemoGagePort.GetLastGage: Integer;'));
  FW.Refused('c2g-notread (the property reads FLog, not GetLog)', R2('c2g-notread',
    procedure(pRoot: string)
    begin
      GetLogEdit(pRoot, 'function GetLog: TStrings;', 'FLog');
    end), 'duplicate-identifier');
  FW.Refused('c2h-sig (another signature)', R2('c2h-sig',
    procedure(pRoot: string)
    begin
      GetLogEdit(pRoot, 'function GetLog(pIndex: Integer = 0): TStrings;', 'FLog');
    end), 'duplicate-identifier');
end;

procedure TW6More.RunC7iLblB4f;
begin
  // (c7i) member-unsupported: an indexed property read through the interface
  var C7i: TW6Plan:= R2('c7i-indexed',
    procedure(pRoot: string)
    begin
      IndexedEdit(pRoot, '', '    Log.Add(''first '' + Lines[0]);');
    end);
  Accepted('c7i-indexed', C7i, 'member-unsupported');
  FRec.Add('c7i-indexed the interface declares the indexed property and its getter verbatim', C7i.Text.Contains('    function GetLines(pIndex: Integer): string;') and
    C7i.Text.Contains('    property Lines[pIndex: Integer]: string read GetLines;') and C7i.Text.Contains('  Result := Lines[pIndex];'));
  FW.Refused('c7i-default (a default array property)', R2('c7i-default',
    procedure(pRoot: string)
    begin
      IndexedEdit(pRoot, '; default', '    Log.Add(''first '' + Lines[0]);');
    end), 'member-unsupported');
  var C7iW: TW6Plan:= R2('c7i-write',
    procedure(pRoot: string)
    begin
      IndexedEdit(pRoot, '', '    Log.Add(''first '' + Lines[0]);');
      var G: string:= TPath.Combine(pRoot, 'DemoGagePort.pas');
      TT3s5bTx.EditFile(G, '    function GetLine(pIndex: Integer): string;', '    function GetLine(pIndex: Integer): string;' + LF + '    procedure SetLine(pIndex: Integer; const pValue: string);');
      TT3s5bTx.EditFile(G, 'string read GetLine;', 'string read GetLine write SetLine;');
      TT3s5bTx.EditFile(G, CtorLine, 'procedure TDemoGagePort.SetLine(pIndex: Integer; const pValue: string);' + LF + 'begin' + LF + '  FLog[pIndex] := pValue;' + LF + 'end;' + LF + LF + CtorLine);
      TT3s5bTx.EditFile(TPath.Combine(pRoot, 'DemoUIConnect.pas'), '    Log.Add(''first '' + Lines[0]);', '    Lines[0] := ''x'';');
    end);
  FRec.Add('c7i-write (a write to the indexed property) is never mechanical', not SameText(C7iW.Verdict, 'mechanical'), C7iW.Detail);
  // (lbl) a refusal is labelled with the kind of the symbol it names, not of the first need
  var Lbl: TW6Plan:= FW.Plan('sigincyclelabel', 'R1Extend.dproj', 'lbl-record', nil);
  FW.Refused('lbl-record', Lbl, 'signature-in-cycle');
  FRec.Add('lbl-record the refusal names `TR1TitleKind` (record), not (var)', Lbl.Text.Contains('`TR1TitleKind` (record): refused: signature-in-cycle') and
    (not Lbl.Text.Contains('`TR1TitleKind` (var)')), TRegEx.Match(Lbl.Text, '(?m)^.*refused: signature-in-cycle.*$', [roIgnoreCase]).Value);
  // (b4f) Part B: a class handed over through a base class (implementation edge)
  var B4f: TW6Plan:= FW.Plan('b4fbase', 'B4fBase.dproj', 'b4f-base', nil);
  Accepted('b4f-base', B4f, 'base-class');
  FRec.Add('b4f-base TBfShapeBase carries Name; `is` and `(X as ...)` switch to it', B4f.Text.Contains('TBfShape = class(TBfShapeBase)') and
    B4f.Text.Contains('if pShape is TBfShapeBase then') and B4f.Text.Contains('(pShape as TBfShapeBase).Name'));
  var B4fCast: TW6Plan:= FW.Plan('b4fbase', 'B4fBase.dproj', 'b4f-cast',
    procedure(pRoot: string)
    begin
      TT3s5bTx.EditFile(TPath.Combine(pRoot, 'BfCanvas.pas'), '    Writeln(''paint '', (pShape as TBfShape).Name, '' style '', pStyle);',
        '    Writeln(''paint '', TBfShape(pShape).Name, '' style '', pStyle);');
    end);
  FRec.Add('b4f-cast (a hard cast) refused, naming the site BfCanvas.pas:31', (not SameText(B4fCast.Verdict, 'mechanical')) and
    B4fCast.Text.Contains('through a base class: `TBfShape` (class): refused: base-class -- `BfCanvas.pas:31`'), B4fCast.Detail);
end;

procedure TW6More.Run;
begin
  RunC6;
  RunC2;
  RunC7iLblB4f;
end;

procedure TDLT3s5bCyclefixW6MoreTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if TT3s5bLib.Available then
    TW6More.Execute('t3s5bw6more', FRec);
end;

procedure TDLT3s5bCyclefixW6MoreTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s5bCyclefixW6MoreTest.T1CyclefixW6MoreCheck(const pId: string);
begin
  if not TT3s5bLib.Available then
    Assert.Pass('SKIP: no platform library DB at ' + TT3s5bLib.Source);
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1CyclefixW6MoreCheck', [
    'c6d-indent m0 planned (exit 0)', 'c6d-indent m1 no refused: manual-edit', 'c6d-indent m2 verdict mechanical',
    'c6d-indent followed (exit 0) and no cycle remains', 'c6d-indent the plan names no unrecognised block',
    'c6d-same (header at the declarations'' indent) still not recognised',
    'c6e-sameline m0 planned (exit 0)', 'c6e-sameline m1 no refused: manual-edit', 'c6e-sameline m2 verdict mechanical',
    'c6e-sameline followed (exit 0) and no cycle remains', 'c6e-sameline the leaf declares the moved global under its own keyword line',
    'c6e-sameline no unit keeps an emptied keyword line',
    'c6e-keep m0 planned (exit 0)', 'c6e-keep m1 no refused: manual-edit', 'c6e-keep m2 verdict mechanical',
    'c6e-keep followed (exit 0) and no cycle remains', 'c6e-keep a keyword line stays above the global that remains',
    'c6e-two (two declarations on the keyword line) still refused',
    'c2-clean the plan emits IDemoGagePortSurface (the text c2d copies)',
    'c2d-same m0 planned (exit 0)', 'c2d-same m1 no refused: duplicate-identifier', 'c2d-same m2 verdict mechanical',
    'c2d-same followed (exit 0) and no cycle remains', 'c2d-same the plan says the interface is reused', 'c2d-same the leaf still declares it exactly once',
    'c2e-diff m0 planned (exit 0)', 'c2e-diff m1 no refused: duplicate-identifier', 'c2e-diff m2 verdict mechanical',
    'c2e-diff followed (exit 0) and no cycle remains', 'c2e-diff IDemoGagePortSurface2 is declared, implemented and cast to',
    'c2f-getter m0 planned (exit 0)', 'c2f-getter m1 no refused: duplicate-identifier', 'c2f-getter m2 verdict mechanical',
    'c2f-getter followed (exit 0) and no cycle remains', 'c2f-getter the class keeps ONE GetLog (declaration and body), GetLastGage is added',
    'c2g-notread (the property reads FLog, not GetLog) r0 planned (exit 0)', 'c2g-notread (the property reads FLog, not GetLog) r1 refused: duplicate-identifier',
    'c2h-sig (another signature) r0 planned (exit 0)', 'c2h-sig (another signature) r1 refused: duplicate-identifier',
    'c7i-indexed m0 planned (exit 0)', 'c7i-indexed m1 no refused: member-unsupported', 'c7i-indexed m2 verdict mechanical',
    'c7i-indexed followed (exit 0) and no cycle remains', 'c7i-indexed the interface declares the indexed property and its getter verbatim',
    'c7i-default (a default array property) r0 planned (exit 0)', 'c7i-default (a default array property) r1 refused: member-unsupported',
    'c7i-write (a write to the indexed property) is never mechanical',
    'lbl-record r0 planned (exit 0)', 'lbl-record r1 refused: signature-in-cycle',
    'lbl-record the refusal names `TR1TitleKind` (record), not (var)',
    'b4f-base m0 planned (exit 0)', 'b4f-base m1 no refused: base-class', 'b4f-base m2 verdict mechanical',
    'b4f-base followed (exit 0) and no cycle remains', 'b4f-base TBfShapeBase carries Name; `is` and `(X as ...)` switch to it',
    'b4f-cast (a hard cast) refused, naming the site BfCanvas.pas:31']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s5bCyclefixW6MoreTest);

end.
