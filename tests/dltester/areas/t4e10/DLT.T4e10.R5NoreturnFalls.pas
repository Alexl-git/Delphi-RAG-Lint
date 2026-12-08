unit DLT.T4e10.R5NoreturnFalls;

/// <summary>Twin of run_v166_R5_noreturn_falls.ps1: lane R5 (1.66), noreturn-contract "falls off" findings held to the W1080 shapes of tests\fixtures\v166-r5-noreturn\uNrFall.pas (F* lines fire once, S1 nothing else falls off, H1 the NOHINT line carries no finding).</summary>
/// <remarks>Compile-free (engine only, process route). 8 checks (index, markers, F1..F3, S1, H1) -> 8 tests; the runner prints one F check per FIRE marker (3 expected) and one H1 per NOHINT marker (1 expected), the twin pins both counts through the 'markers' check. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_R5_noreturn_falls.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10R5NoreturnFallsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10R5Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.T4e10.Common;

const
  RULE = 'noreturn-contract';
  FIRE_COUNT = 3;
  NOHINT_COUNT = 1;
  C_INDEX = 'index exit 0';
  C_MARKERS = 'markers read (3 FIRE, 1 NOHINT)';
  C_F: array[0..FIRE_COUNT - 1] of string = ('F1 falls off once (W1080 shape)', 'F2 falls off once (W1080 shape)',
    'F3 falls off once (W1080 shape)');
  C_S1 = 'S1 no falls-off finding where dcc64 is silent';
  C_H1 = 'H1 NOHINT line has no finding (noreturn on the implementation header)';

function Ids: TArray<string>;
begin
  Result:= [C_INDEX, C_MARKERS, C_F[0], C_F[1], C_F[2], C_S1, C_H1];
end;

procedure TDLT4e10R5NoreturnFallsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('t4e10r5');
  try
    try
      var Dir: string:= Fx.P('fx');
      Fx.CopyFixture('tests\fixtures\v166-r5-noreturn', 'fx');
      var Ix: TC4Res:= Fx.Run(['index', Dir, '--db', Fx.Db]);
      FRec.Add(C_INDEX, Ix.Code = 0, 'exit ' + Ix.Code.ToString);
      var UnitPath: string:= TPath.Combine(Dir, 'uNrFall.pas');
      var Fire: TList<Integer>:= TList<Integer>.Create;
      var NoHint: TList<Integer>:= TList<Integer>.Create;
      try
        var Lines: TArray<string>:= TFile.ReadAllLines(UnitPath);
        for var I: Integer:= 0 to High(Lines) do
        begin
          if TRegEx.IsMatch(Lines[I], ';\s*//\s*FIRE noreturn-contract\s*$') then
            Fire.Add(I + 1);
          if TRegEx.IsMatch(Lines[I], ';\s*//\s*NOHINT\s*$') then
            NoHint.Add(I + 1);
        end;
        FRec.Add(C_MARKERS, (Fire.Count = FIRE_COUNT) and (NoHint.Count = NOHINT_COUNT),
          'fire=' + Fire.Count.ToString + ' nohint=' + NoHint.Count.ToString);
        Fx.OutOnly:= True;
        var L: TC4Res:= Fx.Run(['lint', UnitPath, '--db', Fx.Db, '--rule', RULE, '--json']);
        var All: TList<TJSONObject>:= TList<TJSONObject>.Create;
        var Falls: TList<TJSONObject>:= TList<TJSONObject>.Create;
        try  // dl:ok nested-try-depth@a58c -- REVIEWED 2026-12-08 DTEST4E-LINT: test cleanup nesting mirrors the runner resource scopes
          if L.J is TJSONArray then
            for var V: TJSONValue in TJSONArray(L.J) do
              if (V is TJSONObject) and (C4Str(V, 'rule') = RULE) then
              begin
                All.Add(TJSONObject(V));
                if C4Rx(C4Str(V, 'message'), 'falls off') then
                  Falls.Add(TJSONObject(V));
              end;
          for var K: Integer:= 0 to FIRE_COUNT - 1 do
          begin
            var N: Integer:= 0;
            var Sev: string:= '';
            if K < Fire.Count then
              for var O: TJSONObject in Falls do
                if C4Int(O, 'start_line') = Fire[K] then
                begin
                  Inc(N);
                  Sev:= C4Str(O, 'severity');
                end;
            FRec.Add(C_F[K], (K < Fire.Count) and (N = 1) and (Sev = 'warning'), 'n=' + N.ToString);
          end;
          var Extra: string:= '';
          for var O: TJSONObject in Falls do
            if not Fire.Contains(C4Int(O, 'start_line')) then
              Extra:= Extra + (if Extra = '' then '' else ',') + C4Int(O, 'start_line').ToString;
          FRec.Add(C_S1, Extra = '', Extra);
          var Hits: Integer:= 0;
          for var Ln: Integer in NoHint do
            for var O: TJSONObject in All do
              if C4Int(O, 'start_line') = Ln then
                Inc(Hits);
          FRec.Add(C_H1, (NoHint.Count = NOHINT_COUNT) and (Hits = 0), 'hits=' + Hits.ToString);
        finally
          Falls.Free;
          All.Free;
        end;
      finally
        NoHint.Free;
        Fire.Free;
      end;
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e10R5NoreturnFallsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10R5NoreturnFallsTest.TT4e10R5Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10R5Check', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10R5NoreturnFallsTest);

end.
