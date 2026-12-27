unit DLT.V290w56.Runner;

/// <summary>2.9 W56: indexes a fixture folder against the small stand-in library of the area and compares the stored effect
/// summary of every named routine, letter by letter.</summary>

interface

uses
  DLT.T2c4.Common;

/// <summary>Records one check per routine and an 'index' check.</summary>
/// <param name="pRec">Receives the checks; the caller owns it.</param>
/// <param name="pFolder">The folder under fixtures that holds the unit.</param>
/// <param name="pWanted">Rows <c>routine=summary</c>; an empty summary is "effect-free".</param>
procedure RunEffects(pRec: TC4Rec; const pFolder: string; const pWanted: TArray<string>);

/// <summary>The check ids RunEffects records, for TC4Registry.</summary>
/// <param name="pWanted">The same rows.</param>
/// <returns>'index', then the routine names in lower case.</returns>
function EffectIds(const pWanted: TArray<string>): TArray<string>;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  FIXTURES  = 'tests\dltester\areas\v290w56\fixtures\';
  SHOWN_OUT = 600;   { characters of the tool output in a failure message }

function EffectIds(const pWanted: TArray<string>): TArray<string>;
begin
  Result:= ['index'];
  for var Row: string in pWanted do Result:= Result + [LowerCase(Row.Split(['='])[0])];
end;

procedure RunEffects(pRec: TC4Rec; const pFolder: string; const pWanted: TArray<string>);
begin
  var Fx: TC4Fx:= TC4Fx.Create('v290w56' + pFolder);
  try
    Fx.CopyFixture(FIXTURES + 'lib', 'lib');
    Fx.CopyFixture(FIXTURES + pFolder, 'src');
    var Lib: TC4Res:= Fx.Run(['index', Fx.P('lib'), '--db', Fx.P('lib.sqlite'), '--deep']);
    var Prj: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Fx.P('w56.sqlite'), '--deep', '--library-db', Fx.P('lib.sqlite')]);
    pRec.Add('index', (Lib.Code = 0) and (Prj.Code = 0), Copy(Lib.Out + Prj.Out, 1, SHOWN_OUT));
    var Q: TC4Res:= Fx.Run(['sql', '--db', Fx.P('w56.sqlite'), '--query',
      'SELECT s.name || ''='' || COALESCE(f.effect_summary, '''') || ''='' || COALESCE(f.effect_free, '''') || '' '' || ' +
      'COALESCE(f.effect_witness, '''') AS row FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id ORDER BY s.name']);
    for var Row: string in pWanted do
    begin
      var Name: string:= Row.Split(['='])[0];
      var Wanted: string:= Row.Substring(Length(Name) + 1);
      var M: TMatch:= TRegEx.Match(Q.Out, '(?m)^\s*' + Name + '=(\S*)=([01])(.*)$');
      var Got: string:= if M.Success then M.Groups[1].Value else '#';
      { effect-free is said in two places: they must agree }
      var IsFree: Boolean:= M.Success and (M.Groups[2].Value = '1');
      pRec.Add(LowerCase(Name), (Got = Wanted) and (IsFree = (Wanted = '')), Name + ' is ''' + Got + ''', wanted ''' + Wanted +
        '''' + (if M.Success then M.Groups[3].Value else ' ' + Copy(Q.Out, 1, SHOWN_OUT)));
    end;
  finally
    Fx.Free;
  end;
end;

end.
