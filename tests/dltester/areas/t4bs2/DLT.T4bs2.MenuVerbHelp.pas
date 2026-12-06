unit DLT.T4bs2.MenuVerbHelp;

/// <summary>Twin of run_menu_verb_help.ps1 (DTEST4B slice 2, 1.68): menu-tree --help and menu-drift --help (and -h) print their own help: the registry entry help line and every flag, no global banner, byte-identical stdout, the X-26 source guard on DRagLint.CLI.pas, and the banner controls.</summary>
/// <remarks>Spawned engine; the entry is features\entries\menu-tree.json of this tree. The 44 check ids are those of the runner with the entry as shipped (one help line, six flags per verb). Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_menu_verb_help.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2MenuVerbHelpTest = class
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
    procedure T1MenuVerbHelpCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  DLT.T4bs2.Common;

function ReadEntry: TJSONObject;
begin
  Result:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo('features\entries\menu-tree.json'), TEncoding.UTF8)) as TJSONObject;
end;

function HelpOf(pFx: TC4Fx; const pArgs: array of string; out pCode: Integer): string;
begin
  var R: TDLProcResult:= TT3.Go(pFx, pArgs);
  pCode:= R.ExitCode;
  Result:= R.StdOut.Replace(#13#10, #10).TrimRight([#10]);
end;

function HardCoded(const pSrc: string): Boolean;
begin
  var M: TMatch:= TRegEx.Match(pSrc, 'procedure PrintMenuVerbHelp\(.*?\r?\nend;', [roSingleLine]);
  Result:= M.Success and TRegEx.IsMatch(M.Value, 'Writeln\(''\s+drag-lint menu-', [roIgnoreCase]);
end;

procedure TDLT4bs2MenuVerbHelpTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2menuverbhelp');
  try
    var Entry: TJSONObject:= ReadEntry;
    try
      var Surfs: TJSONArray:= Entry.GetValue<TJSONArray>('surfaces');
      for var S: TJSONValue in Surfs do
      begin
        if S.GetValue<string>('type', '') <> 'cli' then
          Continue;
        var Verb: string:= S.GetValue<string>('verb', '');
        for var Tok: string in ['--help', '-h'] do
        begin
          var Code: Integer;
          var Txt: string:= HelpOf(Fx, [Verb, Tok], Code);
          var N: string:= Verb + ' ' + Tok;
          FRec.Add(N + ' exit 0', Code = 0, 'code=' + IntToStr(Code));
          FRec.Add(N + ' has no global banner', (not C4Rx(Txt, 'COMMON QUESTIONS')) and (not C4Rx(Txt, 'Delphi-RAG-Lint: symbol-aware')));
          for var H: TJSONValue in S.GetValue<TJSONArray>('help') do
            FRec.Add(N + ' prints entry help line', Txt.Contains(H.Value.TrimRight));
          for var F: TJSONValue in S.GetValue<TJSONArray>('flags') do
            FRec.Add(N + ' mentions ' + F.GetValue<string>('name', ''), Txt.Contains(F.GetValue<string>('name', '')));
        end;
      end;
      for var S: TJSONValue in Surfs do
      begin
        if S.GetValue<string>('type', '') <> 'cli' then
          Continue;
        var Verb: string:= S.GetValue<string>('verb', '');
        var Want: string:= '';
        for var H: TJSONValue in S.GetValue<TJSONArray>('help') do
          Want:= Want + H.Value + #13#10;
        var R: TDLProcResult:= TT3.Go(Fx, [Verb, '--help']);
        FRec.Add(Verb + ' --help stdout is byte-identical to the registry help lines', R.StdOut = Want, 'got=' + IntToStr(Length(R.StdOut)) + ' want=' + IntToStr(Length(Want)) + ' bytes');
        if Verb = 'menu-tree' then
          FRec.Add('control: the byte check rejects one extra byte', (Want + ' ') <> Want);
      end;
    finally
      Entry.Free;
    end;
    var Cli: string:= TFile.ReadAllText(TDLPaths.Repo('src\cli\DRagLint.CLI.pas'), TEncoding.ASCII);
    FRec.Add('X-26: PrintMenuVerbHelp has no hard-coded verb text', not HardCoded(Cli));
    FRec.Add('X-26: PrintMenuVerbHelp calls the generated WriteVerbHelp', TRegEx.IsMatch(Cli, 'procedure PrintMenuVerbHelp\(.*?WriteVerbHelp\(AVerb\)', [roSingleLine, roIgnoreCase]));
    var Planted: string:= 'procedure PrintMenuVerbHelp(const AVerb: string);'#13#10'begin'#13#10'  Writeln(''  drag-lint menu-tree --project'');'#13#10'end;';
    FRec.Add('control: the check detects a hard-coded Writeln', HardCoded(Planted));
    var C0: Integer;
    var B: string:= HelpOf(Fx, ['--help'], C0);
    FRec.Add('control: bare --help prints the banner', (C0 = 0) and C4Rx(B, 'COMMON QUESTIONS'));
    B:= HelpOf(Fx, ['index', '--help'], C0);
    FRec.Add('control: index --help still prints the banner', (C0 = 0) and C4Rx(B, 'COMMON QUESTIONS'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs2MenuVerbHelpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2MenuVerbHelpTest.T1MenuVerbHelpCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1MenuVerbHelpCheck', [
    'menu-tree --help exit 0', 'menu-tree --help has no global banner', 'menu-tree --help prints entry help line', 'menu-tree --help mentions --project',
    'menu-tree --help mentions --db', 'menu-tree --help mentions --root', 'menu-tree --help mentions --with-dfm', 'menu-tree --help mentions --format',
    'menu-tree --help mentions --output', 'menu-tree -h exit 0', 'menu-tree -h has no global banner', 'menu-tree -h prints entry help line',
    'menu-tree -h mentions --project', 'menu-tree -h mentions --db', 'menu-tree -h mentions --root', 'menu-tree -h mentions --with-dfm',
    'menu-tree -h mentions --format', 'menu-tree -h mentions --output', 'menu-drift --help exit 0', 'menu-drift --help has no global banner',
    'menu-drift --help prints entry help line', 'menu-drift --help mentions --project', 'menu-drift --help mentions --db', 'menu-drift --help mentions --registry',
    'menu-drift --help mentions --with-dfm', 'menu-drift --help mentions --format', 'menu-drift --help mentions --output', 'menu-drift -h exit 0',
    'menu-drift -h has no global banner', 'menu-drift -h prints entry help line', 'menu-drift -h mentions --project', 'menu-drift -h mentions --db',
    'menu-drift -h mentions --registry', 'menu-drift -h mentions --with-dfm', 'menu-drift -h mentions --format', 'menu-drift -h mentions --output',
    'menu-tree --help stdout is byte-identical to the registry help lines', 'control: the byte check rejects one extra byte',
    'menu-drift --help stdout is byte-identical to the registry help lines', 'X-26: PrintMenuVerbHelp has no hard-coded verb text',
    'X-26: PrintMenuVerbHelp calls the generated WriteVerbHelp', 'control: the check detects a hard-coded Writeln', 'control: bare --help prints the banner',
    'control: index --help still prints the banner']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2MenuVerbHelpTest);

end.
