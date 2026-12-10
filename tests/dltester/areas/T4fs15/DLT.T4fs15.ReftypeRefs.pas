unit DLT.T4fs15.ReftypeRefs;

/// <summary>Twin of run_reftype_refs.ps1 (lane REFTYPE): a type named ONLY inside a procedural / anonymous-method type declaration, or as the element of a
/// `set of` / `array of` / `class of` declaration, carries one type_use ref; names used only in initializer / bound / default-value / attribute positions
/// carry exactly one ref per name and line; a parameter NAME is never a type_use; uses-audit keeps the two "only" definition units.</summary>
/// <remarks>Twin of run_reftype_refs.ps1. Check for check: the probe checks (19 markers, 31 names), the init-probe checks (15 markers, 20 names), the
/// two negative checks and the four uses-audit checks, each with the runner's condition (name compares are case-insensitive as PowerShell -eq / -in /
/// -match). The "<marker> marker found" arm is a test per marker. The fixtures are the runner's own tests\index\reftype sources, indexed into a scratch DB.
/// Not thread-safe. Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_reftype_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15ReftypeRefsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check label of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S15ReftypeCheck(const pId: string);
    /// <summary>One test case per "marker found" arm of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S15ReftypeMarkerCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs15.H2Common;

type
  TExp = record
    Marker: string;
    Names: TArray<string>;
  end;

const
  ID_PROBE = 'probe indexed (type_use rows present)';
  ID_PARAM = 'no parameter NAME is a type_use';
  ID_AUDIT_ARR = 'uses-audit returned a JSON array';
  ID_AUDIT_KEEP = 'uses-audit keeps uRefTypeOnlyDefs (signature-only use)';
  ID_INIT = 'init probe indexed (rows present)';
  ID_DECL = 'no declared name in an initializer line is a ref';
  ID_IAUDIT_ARR = 'uses-audit (init) returned a JSON array';
  ID_IAUDIT_KEEP = 'uses-audit keeps uRefInitOnlyDefs (initializer-only use)';
  TypeExp: array[0..18] of TExp = (
    (Marker: 'M-REFFUNC'; Names: ['TRtParamA', 'TRtResA']), (Marker: 'M-REFPROC'; Names: ['TRtParamB']),
    (Marker: 'M-METHFUNC'; Names: ['TRtParamC', 'TRtResC']), (Marker: 'M-PLAINPROC'; Names: ['TRtParamD']),
    (Marker: 'M-GENRES'; Names: ['TFunc', 'TRtGenE']), (Marker: 'M-GENPARAM'; Names: ['TProc', 'TRtGenF']),
    (Marker: 'M-OPENARR'; Names: ['TRtOpenG']), (Marker: 'M-DEFAULT'; Names: ['TRtDefH']),
    (Marker: 'M-ARRRES'; Names: ['TArray', 'TRtArrI']), (Marker: 'M-SETOF'; Names: ['TRtSetO']),
    (Marker: 'M-ARROF'; Names: ['TRtArrP']), (Marker: 'M-IDXARR'; Names: ['TRtIdxQ', 'TRtElemQ']),
    (Marker: 'M-CLASSOF'; Names: ['TRtClsR']), (Marker: 'M-NESTGEN'; Names: ['TRtGenS', 'TRtArgS']),
    (Marker: 'M-FIELD'; Names: ['TRtFieldJ']), (Marker: 'M-METHOPEN'; Names: ['TRtOpenK']),
    (Marker: 'M-METHDEF'; Names: ['TRtDefL', 'TRtResL']), (Marker: 'M-CONST'; Names: ['TRtConstM']),
    (Marker: 'M-VAR'; Names: ['TRtVarN', 'TRtVarResN']));
  InitExp: array[0..14] of TExp = (
    (Marker: 'M-UNTYPED'; Names: ['RiA']), (Marker: 'M-TYPED'; Names: ['RiB']), (Marker: 'M-ARRAY'; Names: ['RiC1', 'RiC2']),
    (Marker: 'M-RECORD'; Names: ['RiD']), (Marker: 'M-DEFVAL'; Names: ['RiF']), (Marker: 'M-FREEDEF'; Names: ['RiF']),
    (Marker: 'M-ENUMVAL'; Names: ['RiH']), (Marker: 'M-RESSTR'; Names: ['RiS']), (Marker: 'M-VARINIT'; Names: ['RiJ']),
    (Marker: 'M-SUBRANGE'; Names: ['RiLo', 'RiHi']), (Marker: 'M-ARRBOUND'; Names: ['RiLo2', 'RiHi2']),
    (Marker: 'M-ATTR'; Names: ['RiAttr', 'RiG']), (Marker: 'M-EXPR'; Names: ['RiE']), (Marker: 'M-SIZEOF'; Names: ['TRiSz']),
    (Marker: 'M-SET'; Names: ['riK1', 'riK2']));
  DeclNames: array[0..6] of string = ('CRiUntyped', 'CRiTyped', 'roA', 'SRiMsg', 'GRiInit', 'pX', 'pY');

function Hits(const pRows: TArray<TH2Ref>; pLine: Integer; const pName: string; const pKind: string = ''): Integer;
begin
  Result:= 0;
  for var R: TH2Ref in pRows do
    if (R.Line = pLine) and SameText(R.Name, pName) and ((pKind = '') or SameText(R.Kind, pKind)) then Inc(Result);
end;

function KindsOf(const pRows: TArray<TH2Ref>; pLine: Integer; const pName: string): string;
begin
  Result:= '';
  for var R: TH2Ref in pRows do
    if (R.Line = pLine) and SameText(R.Name, pName) then Result:= Result + (if Result = '' then '' else ',') + R.Kind;
end;

/// uses-audit --format json: true when the raw stdout is an array; Flagged = entries naming pUnit.
function AuditFlagged(const pRaw, pUnit: string): Integer;
begin
  Result:= 0;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pRaw);
  try
    if V is TJSONArray then
      for var E: TJSONValue in TJSONArray(V) do
        if SameText(E.GetValue<string>('unit', ''), pUnit) then Inc(Result);
  finally
    V.Free;
  end;
end;

procedure TDLT4fs15ReftypeRefsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-reftype');
  try
    var Src: string:= Fx.P('src');
    TH2.CopyPas('tests\index\reftype', Src);
    var Db: string:= TT4fDb.Guard(Fx.P('reftype.sqlite'));
    TT3.Go(Fx, ['index', Src, '--db', Db]);

    var Mk: TDictionary<string, Integer>:= TH2.Markers(TFile.ReadAllText(TPath.Combine(Src, 'uRefTypeProbe.pas')));
    try
      var Rows: TArray<TH2Ref>:= TH2.RefRows(Fx, Db, 'uRefTypeProbe.pas');
      var Tu: TArray<TH2Ref>:= nil;
      for var R: TH2Ref in Rows do
        if SameText(R.Kind, 'type_use') then Tu:= Tu + [R];
      FRec.Add(ID_PROBE, Length(Tu) > 0, 'rows=' + IntToStr(Length(Tu)));
      for var E: TExp in TypeExp do
      begin
        var Line: Integer;
        var Found: Boolean:= Mk.TryGetValue(E.Marker, Line) and (Line <> 0);
        FRec.Add(E.Marker + ' marker found', Found);
        if not Found then Continue;
        for var N: string in E.Names do
        begin
          var H: Integer:= Hits(Tu, Line, N);
          FRec.Add(E.Marker + ' type_use ' + N, H = 1, 'line=' + IntToStr(Line) + ' hits=' + IntToStr(H));
        end;
      end;
      var ParamHits: Integer:= 0;
      for var R: TH2Ref in Tu do
        if TRegEx.IsMatch(R.Name, '^p[A-Z]$', [roIgnoreCase]) then Inc(ParamHits);
      FRec.Add(ID_PARAM, ParamHits = 0, 'hits=' + IntToStr(ParamHits));
    finally
      Mk.Free;
    end;

    var Raw: string:= TT3.Go(Fx, ['uses-audit', TPath.Combine(Src, 'uRefTypeOnly.pas'), '--db', Db, '--format', 'json']).StdOut;
    FRec.Add(ID_AUDIT_ARR, Raw.Trim.StartsWith('['), Raw.Trim);
    FRec.Add(ID_AUDIT_KEEP, AuditFlagged(Raw, 'uRefTypeOnlyDefs') = 0, Raw.Trim);

    var IMk: TDictionary<string, Integer>:= TH2.Markers(TFile.ReadAllText(TPath.Combine(Src, 'uRefInitProbe.pas')));
    try
      var IRows: TArray<TH2Ref>:= TH2.RefRows(Fx, Db, 'uRefInitProbe.pas');
      FRec.Add(ID_INIT, Length(IRows) > 0, 'rows=' + IntToStr(Length(IRows)));  // dl:ok duplicate-code@615d -- REVIEWED 2026-12-09 DTEST4F: ported check kept check-for-check identical to its runner; the per-reftype blocks repeat by design
      for var E: TExp in InitExp do
      begin
        var Line: Integer;
        var Found: Boolean:= IMk.TryGetValue(E.Marker, Line) and (Line <> 0);
        FRec.Add(E.Marker + ' marker found', Found);
        if not Found then Continue;
        for var N: string in E.Names do
        begin
          var H: Integer:= Hits(IRows, Line, N);
          FRec.Add(E.Marker + ' ref ' + N, H = 1, 'line=' + IntToStr(Line) + ' hits=' + IntToStr(H) + ' kinds=' + KindsOf(IRows, Line, N));
        end;
      end;
      var FreeLine: Integer;
      if not IMk.TryGetValue('M-FREEDEF', FreeLine) then FreeLine:= 0;
      var DeclHits: Integer:= 0;
      for var R: TH2Ref in IRows do
      begin
        var InList: Boolean:= False;
        for var D: string in DeclNames do
          if SameText(D, R.Name) then InList:= True;
        if InList and (R.Line < FreeLine + 1) then Inc(DeclHits);
      end;
      FRec.Add(ID_DECL, DeclHits = 0, 'hits=' + IntToStr(DeclHits));  // dl:ok duplicate-code@2e2a -- REVIEWED 2026-12-09 DTEST4F: ported check kept check-for-check identical to its runner; the per-reftype blocks repeat by design
    finally
      IMk.Free;
    end;

    var IaRaw: string:= TT3.Go(Fx, ['uses-audit', TPath.Combine(Src, 'uRefInitOnly.pas'), '--db', Db, '--format', 'json']).StdOut;
    FRec.Add(ID_IAUDIT_ARR, IaRaw.Trim.StartsWith('['), IaRaw.Trim);
    FRec.Add(ID_IAUDIT_KEEP, AuditFlagged(IaRaw, 'uRefInitOnlyDefs') = 0, IaRaw.Trim);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs15ReftypeRefsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15ReftypeRefsTest.T1S15ReftypeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT4fs15ReftypeRefsTest.T1S15ReftypeMarkerCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllCheckIds: TArray<string>;
begin
  Result:= [ID_PROBE];
  for var E: TExp in TypeExp do
    Result:= Result + TH2.Labels(E.Marker, ' type_use ', E.Names);
  Result:= Result + [ID_PARAM, ID_AUDIT_ARR, ID_AUDIT_KEEP, ID_INIT];
  for var E: TExp in InitExp do
    Result:= Result + TH2.Labels(E.Marker, ' ref ', E.Names);
  Result:= Result + [ID_DECL, ID_IAUDIT_ARR, ID_IAUDIT_KEEP];
end;

function AllMarkerIds: TArray<string>;
begin
  Result:= nil;
  for var E: TExp in TypeExp do
    Result:= Result + [E.Marker + ' marker found'];
  for var E: TExp in InitExp do
    Result:= Result + [E.Marker + ' marker found'];
end;

initialization
  TC4Registry.Add('T1S15ReftypeCheck', AllCheckIds);
  TC4Registry.Add('T1S15ReftypeMarkerCheck', AllMarkerIds);
  TDUnitX.RegisterTestFixture(TDLT4fs15ReftypeRefsTest);

end.
