unit DLT.T4fs16.UnitLevelCallResolution;

/// <summary>Twin of run_unit_level_call_resolution.ps1 (OPTION 4): a BARE call resolves to a unit-level (free) routine, in the call's own unit or in a unit it USES. Fixture ulcallee (exports ExportedHelper / Both / Scaled x2, hides HiddenHelper), ulother (indexed, not used), ulcaller (TFoo with Emit / Run / DottedProbe, free Emit / Both / LocalOnly / CallerFree); the call_edges read back through the engine `sql` verb. Pins own-unit and used-unit rungs, the method-shadows-free ordering, the implementation-section visibility filter, not-used units, own-unit-beats-used-unit, dotted calls, arity narrowing of a free overload set, and the closed set of edges.</summary>
/// <remarks>Twin of run_unit_level_call_resolution.ps1, check for check (16 checks, one id per runner label). The runner reads call_edges with sqlite3.dll; the twin reads the same SELECT (src, target, confidence, signature) through `sql --json` on the scratch DB, and applies HasEdge / EdgeConf / EdgeSig exactly (prefix match on "src|tgt|", first match, '|' in a signature written '/'). Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unit_level_call_resolution.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16UnitLevelCallResolutionTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id (the runner's label).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UnitLevelCallResolutionS16Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  DLT.Process,
  DLT.T4f.Common,
  DLT.TwinKit,
  DLT.T4fs16.H2Common;

const
  IdIndex = 'index exits 0';
  IdSame = 'free -> free routine in the SAME unit';
  IdSameConf = '...and the edge is certain';
  IdMethod = 'METHOD -> free routine in the same unit (the 520 bucket)';
  IdImpl = 'same-unit IMPLEMENTATION-section routine still resolves';
  IdUsed = 'free -> INTERFACE routine of a USED unit';
  IdEmit = 'bare Emit in TFoo.Run -> the METHOD, not the free routine';
  IdEmitNot = '...and NOT to the free ulcaller.Emit';
  IdHidden = 'implementation-section routine of ANOTHER unit does NOT bind';
  IdNotUsed = 'routine of a NOT-USED unit does NOT bind';
  IdBoth = 'own unit wins over a used unit (Both)';
  IdBothNot = '...and the used unit''s Both does NOT also bind';
  IdDotted = 'DOTTED F.ExportedHelper does NOT bind to the free routine';
  IdScaled = 'Scaled(1) binds to the 1-argument overload';
  IdScaledConf = '...and the overload choice is certain';
  IdClosed = 'no call edge outside the expected set (no widening)';
  EdgeQuery = 'SELECT src.qualified_name, tgt.qualified_name, ce.confidence, COALESCE(tgt.signature,'''') FROM call_edges ce JOIN refs r ON r.id = ce.ref_id ' +
    'JOIN symbols src ON src.id = r.enclosing_symbol_id JOIN symbols tgt ON tgt.id = ce.target_symbol_id';
  FieldConf = 2;
  FieldSig = 3;

function Src(const pLines: array of string): string;
begin
  Result:= string.Join(#10, pLines) + #10;
end;

function Callee: string;
begin
  Result:= Src(['unit ulcallee;', '', 'interface', '', 'procedure ExportedHelper;', 'procedure Both;', 'function Scaled(const A: Integer): Integer; overload;',
    'function Scaled(const A, B: Integer): Integer; overload;', '', 'implementation', '', 'procedure HiddenHelper;', 'begin', 'end;', '', 'procedure ExportedHelper;',
    'begin', '  HiddenHelper;', 'end;', '', 'procedure Both;', 'begin', 'end;', '', 'function Scaled(const A: Integer): Integer;', 'begin', '  Result:= A;', 'end;', '',
    'function Scaled(const A, B: Integer): Integer;', 'begin', '  Result:= A + B;', 'end;', '', 'end.']);
end;

function Other: string;
begin
  Result:= Src(['unit ulother;', '', 'interface', '', 'procedure OnlyThere;', '', 'implementation', '', 'procedure OnlyThere;', 'begin', 'end;', '', 'end.']);
end;

function Caller: string;
begin
  Result:= Src(['unit ulcaller;', '', 'interface', '', 'uses', '  ulcallee;', '', 'type', '  TFoo = class', '  public', '    procedure Emit;', '    procedure Run;',
    '    procedure DottedProbe;', '  end;', '', 'procedure CallerFree;', 'procedure Both;', '', 'implementation', '', 'procedure LocalOnly;', 'begin', 'end;', '',
    'procedure Both;', 'begin', 'end;', '', 'procedure Emit;', 'begin', 'end;', '', 'procedure CallerFree;', 'begin', '  LocalOnly;', '  ExportedHelper;',
    '  HiddenHelper;', '  OnlyThere;', '  Both;', '  Scaled(1);', 'end;', '', 'procedure TFoo.Emit;', 'begin', 'end;', '', 'procedure TFoo.Run;', 'begin',
    '  LocalOnly;', '  Emit;', 'end;', '', 'procedure TFoo.DottedProbe;', 'var', '  F: TFoo;', 'begin', '  F:= nil;', '  F.ExportedHelper;', 'end;', '', 'end.']);
end;

procedure TDLT4fs16UnitLevelCallResolutionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs16-ulcall');
  try
    Fx.Put('ulcallee.pas', Callee);
    Fx.Put('ulother.pas', Other);
    Fx.Put('ulcaller.pas', Caller);
    var Db: string:= TT4fDb.Guard(Fx.P('ulcall.sqlite'));
    var Ix: TDLProcResult:= TH2.Eng(Fx.Work, ['index', Fx.Work, '--db', Db, '--quiet']);
    FRec.Add(IdIndex, Ix.ExitCode = 0);

    var Edges: TArray<string>:= nil;
    var R: TTwinRows:= TH2.Rows(Fx.Work, Db, EdgeQuery);
    for var Row: TArray<string> in R.Rows do
      Edges:= Edges + [Row[0] + '|' + Row[1] + '|' + Row[2] + '|' + Row[3].Replace('|', '/')];

    var HasEdge: TFunc<string, string, Boolean>:= function(pSrc, pTgt: string): Boolean
      begin
        Result:= False;
        for var E: string in Edges do
          if StartsText(pSrc + '|' + pTgt + '|', E) then Exit(True);
      end;
    var EdgePart: TFunc<string, string, Integer, string>:= function(pSrc, pTgt: string; pField: Integer): string
      begin
        Result:= '<none>';
        for var E: string in Edges do
          if StartsText(pSrc + '|' + pTgt + '|', E) then Exit(E.Split(['|'])[pField]);
      end;

    // RUNG 1: the call's OWN unit
    FRec.Add(IdSame, HasEdge('ulcaller.CallerFree', 'ulcaller.LocalOnly'));
    FRec.Add(IdSameConf, EdgePart('ulcaller.CallerFree', 'ulcaller.LocalOnly', FieldConf) = 'certain', 'conf=' + EdgePart('ulcaller.CallerFree', 'ulcaller.LocalOnly', FieldConf));
    FRec.Add(IdMethod, HasEdge('ulcaller.TFoo.Run', 'ulcaller.LocalOnly'));
    FRec.Add(IdImpl, HasEdge('ulcallee.ExportedHelper', 'ulcallee.HiddenHelper'));
    // RUNG 2: units this file USES
    FRec.Add(IdUsed, HasEdge('ulcaller.CallerFree', 'ulcallee.ExportedHelper'));
    // THE ORDERING GUARD
    FRec.Add(IdEmit, HasEdge('ulcaller.TFoo.Run', 'ulcaller.TFoo.Emit'));
    FRec.Add(IdEmitNot, not HasEdge('ulcaller.TFoo.Run', 'ulcaller.Emit'));
    // THE VISIBILITY GUARD
    FRec.Add(IdHidden, not HasEdge('ulcaller.CallerFree', 'ulcallee.HiddenHelper'));
    // a unit that is not USED is not in scope
    FRec.Add(IdNotUsed, not HasEdge('ulcaller.CallerFree', 'ulother.OnlyThere'));
    // own unit beats a used unit for the same name
    FRec.Add(IdBoth, HasEdge('ulcaller.CallerFree', 'ulcaller.Both'));
    FRec.Add(IdBothNot, not HasEdge('ulcaller.CallerFree', 'ulcallee.Both'));
    // NARROW, NEVER WIDEN: a dotted call is not a bare call
    FRec.Add(IdDotted, not HasEdge('ulcaller.TFoo.DottedProbe', 'ulcallee.ExportedHelper'));
    // arity narrows a free overload set
    var Sig: string:= EdgePart('ulcaller.CallerFree', 'ulcallee.Scaled', FieldSig);
    FRec.Add(IdScaled, HasEdge('ulcaller.CallerFree', 'ulcallee.Scaled') and not ContainsText(Sig, 'A, B'), 'sig=' + Sig);
    var Conf: string:= EdgePart('ulcaller.CallerFree', 'ulcallee.Scaled', FieldConf);
    FRec.Add(IdScaledConf, Conf = 'certain', 'conf=' + Conf);
    // no fabricated edges
    var Expected: TArray<string>:= ['ulcallee.ExportedHelper|ulcallee.HiddenHelper', 'ulcaller.CallerFree|ulcaller.LocalOnly', 'ulcaller.CallerFree|ulcaller.Both',
      'ulcaller.CallerFree|ulcallee.ExportedHelper', 'ulcaller.CallerFree|ulcallee.Scaled', 'ulcaller.TFoo.Run|ulcaller.LocalOnly', 'ulcaller.TFoo.Run|ulcaller.TFoo.Emit'];
    var Unexpected: TList<string>:= TList<string>.Create;
    try
      for var E: string in Edges do
      begin
        var Parts: TArray<string>:= E.Split(['|']);
        var Pair: string:= Parts[0] + '|' + Parts[1];
        var Known: Boolean:= False;
        for var X: string in Expected do
          if SameText(X, Pair) then Known:= True;
        if not Known and not Unexpected.Contains(Pair) then Unexpected.Add(Pair);
      end;
      FRec.Add(IdClosed, Unexpected.Count = 0, 'unexpected=' + string.Join(', ', Unexpected.ToArray));
    finally
      Unexpected.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs16UnitLevelCallResolutionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16UnitLevelCallResolutionTest.T1UnitLevelCallResolutionS16Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnitLevelCallResolutionS16Check', [IdIndex, IdSame, IdSameConf, IdMethod, IdImpl, IdUsed, IdEmit, IdEmitNot, IdHidden, IdNotUsed, IdBoth, IdBothNot, IdDotted,
    IdScaled, IdScaledConf, IdClosed]);
  TDUnitX.RegisterTestFixture(TDLT4fs16UnitLevelCallResolutionTest);

end.
