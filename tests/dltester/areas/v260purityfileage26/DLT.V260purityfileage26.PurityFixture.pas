unit DLT.V260purityfileage26.PurityFixture;

/// <summary>Shared runner of the 2.6 purity test areas: indexes one fixture unit with the engine under test, reads the
/// stored effect_summary of each routine back and compares the lines two purity rules flag.</summary>
/// <remarks>Used by areas v260purityfileage26 and v260puritycache26.</remarks>

interface

uses
  DLT.T2c4.Common;

type
  /// <summary>One purity fixture: the unit's source and what is expected of it.</summary>
  TPurityFixture = record
    /// <summary>The area name; also names the scratch folder.</summary>
    Area: string;
    /// <summary>The fixture unit's name, without extension.</summary>
    UnitName: string;
    /// <summary>The fixture unit's source lines.</summary>
    Source: TArray<string>;
    /// <summary>Rows of check id, routine name, wanted flag: <c>-g</c> no / <c>+g</c> a global write, <c>s</c> an
    /// own-field write, <c>?</c> not proven.</summary>
    Sums: TArray<TArray<string>>;
    /// <summary>Rows of check id, rule id, text of the source line, <c>1</c> fires / <c>0</c> silent.</summary>
    Cases: TArray<TArray<string>>;
    /// <summary>Source lines of a library unit; empty = none. It is indexed into its own database, which the index run of
    /// the fixture then reads as its library.</summary>
    LibSource: TArray<string>;
  end;

/// <summary>Indexes the fixture (--deep), records one check per summary row and per lint row, and an 'index' check.</summary>
/// <param name="pRec">Receives the checks; the caller owns it.</param>
/// <param name="pFixture">The source and the expectations.</param>
/// <remarks>lint-all runs with --library-db none, so the verdicts depend on the fixture unit alone.</remarks>
procedure RunPurityFixture(pRec: TC4Rec; const pFixture: TPurityFixture);

/// <summary>The check ids RunPurityFixture records, for TC4Registry.</summary>
/// <param name="pFixture">The fixture.</param>
/// <returns>'index', then the ids of Sums and Cases in order.</returns>
function PurityFixtureIds(const pFixture: TPurityFixture): TArray<string>;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

{ The finding lines of pRule in pOut, as ',n,m,'. }
function HitLines(const pOut, pRule: string): string;
begin
  var Lines: TArray<string>:= [''];
  var Rx: TRegEx:= TRegEx.Create('\((\d+),\d+\):|:(\d+):\d+\s+\[');
  for var L: string in pOut.Split([#10]) do
    if L.Contains(pRule) then
    begin
      var M: TMatch:= Rx.Match(L);
      if M.Success then
        Lines:= Lines + [M.Groups[M.Groups.Count - 1].Value];
    end;
  Result:= string.Join(',', Lines + ['']);
end;

{ The stored effect_summary of routine pName in the sql output pOut ('NAME=summary' rows); '#' when it is missing. }
function SummaryOf(const pOut, pName: string): string;
begin
  var M: TMatch:= TRegEx.Match(pOut, '(?m)^\s*' + pName + '=(\S*)');
  Result:= if M.Success then M.Groups[1].Value else '#';
end;

function PurityFixtureIds(const pFixture: TPurityFixture): TArray<string>;
begin
  Result:= ['index'];
  for var C: TArray<string> in pFixture.Sums do Result:= Result + [C[0]];
  for var C: TArray<string> in pFixture.Cases do Result:= Result + [C[0]];
end;

procedure RunPurityFixture(pRec: TC4Rec; const pFixture: TPurityFixture);
const
  COutHead = 900; { characters of the tool output shown in a failure message }
  CFires   = '1';
  CWithFlag = '+';
begin
  var Fx: TC4Fx:= TC4Fx.Create(pFixture.Area);
  try
    Fx.Put('src\' + pFixture.UnitName + '.pas', string.Join(#10, pFixture.Source) + #10);
    var Db: string:= Fx.P('pf.sqlite');
    var Args: TArray<string>:= ['index', Fx.P('src'), '--db', Db, '--deep'];
    if Length(pFixture.LibSource) > 0 then
    begin
      Fx.Put('lib\MiniLib.pas', string.Join(#10, pFixture.LibSource) + #10);
      Fx.Run(['index', Fx.P('lib'), '--db', Fx.P('lib.sqlite'), '--deep']);
      Args:= Args + ['--library-db', Fx.P('lib.sqlite')];
    end;
    var R: TC4Res:= Fx.Run(Args);
    pRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Q: TC4Res:= Fx.Run(['sql', '--db', Db, '--query',
      'SELECT s.name || ''='' || COALESCE(f.effect_summary, '''') || '' '' || COALESCE(f.effect_witness, '''') AS row ' +
      'FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id ' +
      'WHERE s.kind IN (''function'', ''procedure'', ''method'', ''constructor'') ORDER BY s.name']);
    for var C: TArray<string> in pFixture.Sums do
    begin
      var Sum: string:= SummaryOf(Q.Out, C[1]);
      var Has: Boolean:= (',' + Sum + ',').Contains(',' + Copy(C[2], 2, MaxInt) + ',');
      var Wanted: Boolean:= C[2].StartsWith(CWithFlag);
      pRec.Add(C[0], (Sum <> '#') and not (Has xor Wanted), C[1] + ' effect_summary ''' + Sum + ''' wanted ' + C[2] +
        ' sql out ' + Copy(Q.Out, 1, COutHead));
    end;
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable',
      'side-effect-in-short-circuit,query-name-with-effect']);
    for var C: TArray<string> in pFixture.Cases do
    begin
      var Hits: string:= HitLines(Lint.Out, C[1]);
      var Ln: Integer:= LineOf(pFixture.Source, C[2]);
      var Hit: Boolean:= Hits.Contains(',' + IntToStr(Ln) + ',');
      var Wanted: Boolean:= SameText(C[3], CFires);
      pRec.Add(C[0], (Ln > 0) and not (Hit xor Wanted), C[2] + (if Hit then ' flagged' else ' not flagged') + ' by ' +
        C[1] + ' (line ' + IntToStr(Ln) + '), hits ' + Hits + ' out ' + Copy(Lint.Out, 1, COutHead));
    end;
  finally
    Fx.Free;
  end;
end;

end.