unit DLT.T170a.FlowInlineVardef;

/// <summary>Twin of run_flow_inline_vardef_not_a_read.ps1 (Gitea drag-lint#4): an inline `var X: T;` declares X and must not count as a READ of X. `lint
/// &lt;file&gt; --enable used-before-assignment` (no --db) reports nothing for four shapes where the routine has another inline X (var P + out argument +
/// `for var P in`; var I + `for var I :=`; var S + `for var S in`; var I + `var I := e` in another block), and keeps firing for the two controls: a
/// section var read on an unassigned path (finding on line 15) and an inline initialiser that reads an unassigned local (finding for `y`).</summary>
/// <remarks>All 6 checks of the runner, one test case each (the ids are the runner's messages). Each fixture unit is written to the scratch folder and
/// linted by a spawned engine; stderr is dropped as the runner's 2&gt;$null does. Category t170a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_flow_inline_vardef_not_a_read.ps1 twin.</summary>
  [TestFixture]
  [Category('t170a')]
  TDLT170aFlowInlineVardefTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1InlineVardefCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T170a.Common;

type
  TUbas = record
    Out: string;
    Hits: TArray<string>;
  end;

function Ubas(const pExe, pWork, pName: string; const pLines: array of string): TUbas;
begin
  var P: string:= TPath.Combine(pWork, pName + '.pas');
  TL170.WriteAscii(P, string.Join(#10, pLines) + #10);
  var R: TDLProcResult:= TDLProcess.Run(pExe, ['lint', P, '--enable', 'used-before-assignment'], pWork, 180000);  // dl:ok large-magic-number@3ac2, magic-literal@3ac2 -- REVIEWED 2026-12-18 INT2: fixture literal copied from the twinned PS runner (a timeout in ms, a delay or a row count); the check message prints it, a named constant would only move it
  Result.Out:= R.StdOut.Replace(#13#10, #10).TrimRight([#10]);
  Result.Hits:= nil;
  for var L: string in Result.Out.Split([#10]) do
    if L.Contains('used-before-assignment') then
      Result.Hits:= Result.Hits + [L];
end;

function HitsText(const pHits: TArray<string>): string;
begin
  Result:= string.Join(' | ', pHits);
end;

function AnyHit(const pHits: TArray<string>; const pText: string): Boolean;
begin
  Result:= False;
  for var H: string in pHits do
    if H.ToLower.Contains(pText) then
      Exit(True);
end;

procedure TDLT170aFlowInlineVardefTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1InlineVardefCheck');
  var Work: string:= TDLWorkDir.New('vardef');
  try
    var Exe: string:= TT3.Exe;
    var R1: TUbas:= Ubas(Exe, Work, 'Fx4', ['unit Fx4;', '', 'interface', '', 'type', '  TProj = record', '    Name: string;', '  end;', '  TCfg = record',
      '    Items: TArray<TProj>;', '    function FindByName(const AName: string; out AProject: TProj): Boolean;', '  end;', '',
      'function Run(const ACfg: TCfg; const Names: TArray<string>): Integer;', '', 'implementation', '',
      'function TCfg.FindByName(const AName: string; out AProject: TProj): Boolean;', 'begin', '  AProject := Default(TProj);', '  Result := AName <> '''';', 'end;', '',
      'function Run(const ACfg: TCfg; const Names: TArray<string>): Integer;', 'var', '  Todo: TArray<TProj>;', 'begin', '  Result := 0;', '  for var N in Names do',
      '  begin', '    var P: TProj;', '    if not ACfg.FindByName(N, P) then Exit(2);', '    Todo := Todo + [P];', '  end;', '  for var P in Todo do',
      '    Inc(Result, Length(P.Name));', 'end;', '', 'end.']);
    FRec.Add('1. var P + out arg + for var P in: no finding', Length(R1.Hits) = 0, HitsText(R1.Hits));

    var R2: TUbas:= Ubas(Exe, Work, 'Fx10', ['unit Fx10;', '', 'interface', '', 'function Run(N: Integer): Integer;', '', 'implementation', '',
      'function Run(N: Integer): Integer;', 'begin', '  begin', '    var I: Integer;', '    I := N;', '    Result := I;', '  end;', '  for var I := 0 to N do',
      '    Result := Result + I;', 'end;', '', 'end.']);
    FRec.Add('2. var I + for var I :=: no finding', Length(R2.Hits) = 0, HitsText(R2.Hits));

    var R3: TUbas:= Ubas(Exe, Work, 'Fx11', ['unit Fx11;', '', 'interface', '', 'function Run(const L: TArray<string>): string;', '', 'implementation', '',
      'function Run(const L: TArray<string>): string;', 'begin', '  begin', '    var S: string;', '    S := ''x'';', '    Result := S;', '  end;',
      '  for var S in L do', '    Result := Result + S;', 'end;', '', 'end.']);
    FRec.Add('3. var S + for var S in: no finding', Length(R3.Hits) = 0, HitsText(R3.Hits));

    var R4: TUbas:= Ubas(Exe, Work, 'Fx13', ['unit Fx13;', '', 'interface', '', 'function A(const N: Integer): Integer;', '', 'implementation', '',
      'function A(const N: Integer): Integer;', 'begin', '  begin', '    var I: Integer;', '    I := N;', '    Result := I;', '  end;', '  begin',
      '    var I := N * 2;', '    Result := Result + I;', '  end;', 'end;', '', 'end.']);
    FRec.Add('4. var I + var I := e in another block: no finding', Length(R4.Hits) = 0, HitsText(R4.Hits));

    var R5: TUbas:= Ubas(Exe, Work, 'FxCtl', ['unit FxCtl;', '', 'interface', '', 'function C(const N: Integer): Integer;', '', 'implementation', '',
      'function C(const N: Integer): Integer;', 'var', '  I: Integer;', 'begin', '  if N > 0 then', '    I := N;', '  Result := I;', 'end;', '', 'end.']);
    FRec.Add('5. CONTROL: a section var read on an unassigned path still fires on line 15', AnyHit(R5.Hits, ':15:'), R5.Out);

    var R6: TUbas:= Ubas(Exe, Work, 'FxInit', ['unit FxInit;', '', 'interface', '', 'function D(const N: Integer): Integer;', '', 'implementation', '',
      'function D(const N: Integer): Integer;', 'var', '  Y: Integer;', 'begin', '  if N > 0 then', '    Y := N;', '  var X := Y;', '  Result := X;', 'end;', '', 'end.']);
    FRec.Add('6. CONTROL: an inline initialiser that reads an unassigned local still fires for it', AnyHit(R6.Hits, '"y"'), R6.Out);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170aFlowInlineVardefTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170aFlowInlineVardefTest.T1InlineVardefCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1InlineVardefCheck', ['1. var P + out arg + for var P in: no finding', '2. var I + for var I :=: no finding', '3. var S + for var S in: no finding',
    '4. var I + var I := e in another block: no finding', '5. CONTROL: a section var read on an unassigned path still fires on line 15',
    '6. CONTROL: an inline initialiser that reads an unassigned local still fires for it']);
  TDUnitX.RegisterTestFixture(TDLT170aFlowInlineVardefTest);

end.
