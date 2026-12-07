unit DLT.T4ds1.EnumBareReadScoped;

/// <summary>Twin of run_enum_bare_read_scoped.ps1: the $SCOPEDENUMS fact on enum types (symbols.directives) and the rule enum-bare-read-scoped (warning when a bare read binds to another symbol of the enum's type, hint when it stays unbound, silent for the qualified form, aliases, hidden / plain / inactive / comment cases).</summary>
/// <remarks>All 56 checks of the runner (1:1; the loop checks are named as the runner names them). The four fixture units are tests\dltester\areas\t4ds1\fixtures\enumscoped\*.txt, written byte for byte into a scratch src folder. The manifest-driven `index --all --config --only SecSe --jobs 1`, `sql`, `lint-all` (with and without the disabling config), `lint --rule` and `rules --json` are spawned engine calls. Category t4ds1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_enum_bare_read_scoped.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds1')]
  TDLT4ds1EnumBareReadScopedTest = class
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
    procedure T1EnumBareReadScopedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4ds1.Common;

const
  TAGS_A: array[0..9] of string = ('A_CONST', 'A_VAR', 'A_ANCFIELD', 'A_ANCPROP', 'A_FIELD', 'A_LOCAL', 'A_SAMETYPE_VAR', 'A_SAMETYPE_PROP', 'A_ENUMTARGET', 'A_ENUMCMP');
  TAGS_B: array[0..2] of string = ('B_UNBOUND', 'B_SSALPHA', 'B_SXALPHA');
  TAGS_N: array[0..16] of string = ('N_QUAL', 'N_QUAL2', 'N_QUAL3', 'N_QUAL4', 'N_ALIAS', 'N_HIDDEN', 'N_INACTIVE', 'N_UNPREFIXED_BOUND', 'N_INTTARGET', 'N_ARG_UNTYPED',
    'N_ALIAS_IN', 'N_ALIAS_HERE', 'N_UNBOUND_OTHER', 'N_PLAIN', 'N_AFTEROFF', 'N_IFDEFSWITCH', 'N_COMMENTSWITCH');

var
  GUse: TArray<string>;
  GFacts: string;
  GBinds: string;

/// <summary>1-based line of the single uSeUse.pas line carrying {#tag}; raises when absent or doubled (the runner's FATAL).</summary>
function L(const pTag: string): Integer;
begin
  Result:= 0;
  var N: Integer:= 0;
  for var I: Integer:= 0 to High(GUse) do
    if GUse[I].Contains('{#' + pTag + '}') then
    begin
      Result:= I + 1;
      Inc(N);
    end;
  if N <> 1 then
    raise EArgumentException.Create('marker ' + pTag + ' found ' + IntToStr(N) + 'x');
end;

/// <summary>The scopedenums fact of an enum type from the sql listing, '&lt;missing&gt;' when absent.</summary>
function FactOf(const pType: string): string;
begin
  var M: TMatch:= TRegEx.Match(GFacts, '(?m)^\s*' + pType + '=(\S*)\s*$');
  Result:= (if M.Success then M.Groups[1].Value else '<missing>');
end;

/// <summary>What the index bound a bare read on a line to ('kind:qname', 'NULL' or '&lt;no ref&gt;').</summary>
function BindOf(pLine: Integer; const pName: string): string;
begin
  var M: TMatch:= TRegEx.Match(GBinds, '(?m)^\s*' + IntToStr(pLine) + '\|' + pName + '\|(\S+)\s*$');
  Result:= (if M.Success then M.Groups[1].Value else '<no ref>');
end;

/// <summary>The enum-bare-read-scoped lines of an output that sit on the tagged uSeUse.pas line.</summary>
function HitAt(const pText, pTag: string): TArray<string>;
begin
  Result:= nil;
  var Ln: Integer:= L(pTag);
  for var S: string in pText.Split([#10]) do
  begin
    var T: string:= S.TrimRight([#13]);
    if T.Contains('enum-bare-read-scoped') and TRegEx.IsMatch(T, 'uSeUse\.pas:' + IntToStr(Ln) + ':') then
      Result:= Result + [T];
  end;
end;

/// <summary>The hit lines joined for a detail text.</summary>
function Joined(const pHits: TArray<string>): string;
begin
  Result:= '';
  for var S: string in pHits do
    Result:= Result + (if Result = '' then '' else ' | ') + S.Trim;
end;

procedure TDLT4ds1EnumBareReadScopedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1enumscoped');
  try
    for var N: string in ['uSeTypes.pas', 'uSeHidden.pas', 'uSeBase.pas', 'uSeUse.pas'] do
      Fx.Put('src\' + N, TT4.Fix('enumscoped\' + N + '.txt'));
    var Ls: TStringList:= TStringList.Create;
    try
      Ls.Text:= Fx.Text('src\uSeUse.pas');
      GUse:= Ls.ToStringArray;
    finally
      Ls.Free;
    end;
    var Manifest: string:= Fx.P('manifest.drag-lint.json');
    Fx.Put('manifest.drag-lint.json', '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
      '  "indexes": { "outDir": "out", "sections": [ { "name": "SecSe", "db": "se.sqlite", "include": ["src"] } ] }'#10'}');
    var Db: string:= Fx.P('out\se.sqlite');
    var CfgOff: string:= Fx.P('off.json');
    Fx.Put('off.json', '{ "disabled": [ "enum-bare-read-scoped" ] }');
    var UseSrc: string:= Fx.P('src\uSeUse.pas');

    TT3.Go(Fx, ['index', '--all', '--config', Manifest, '--only', 'SecSe', '--jobs', '1']);
    GFacts:= TT3.Go(Fx, ['sql', '--db', Db, '--query', 'select name || ''='' || coalesce(directives, '''') from symbols where kind = ''enum'' order by name']).Both;
    GBinds:= TT3.Go(Fx, ['sql', '--db', Db, '--query', 'select r.start_line || ''|'' || r.name_text || ''|'' || coalesce(s.kind || '':'' || s.qualified_name, ''NULL'') ' +
      'from refs r join files f on f.id = r.file_id left join symbols s on s.id = r.symbol_id where f.path like ''%uSeUse.pas'' and r.kind = ''read'' and coalesce(r.receiver_text, '''') = '''''] ).Both;
    var OnOut: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--quiet']).Both;
    var OffOut: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--config', CfgOff, '--quiet']).Both;
    var FileOut: string:= TT3.Go(Fx, ['lint', UseSrc, '--db', Db, '--rule', 'enum-bare-read-scoped', '--quiet']).Both;
    var Rules: string:= TT3.Go(Fx, ['rules', '--json']).Both;
    var Total: Integer:= 0;
    for var S: string in OnOut.Split([#10]) do
      if S.Contains('enum-bare-read-scoped') then
        Inc(Total);

    // THE FACT
    FRec.Add('TSeScoped (after $SCOPEDENUMS ON) carries scopedenums', FactOf('TSeScoped') = 'scopedenums', FactOf('TSeScoped'));
    FRec.Add('TSeParen (the (*$ *) spelling, lower case) carries scopedenums', FactOf('TSeParen') = 'scopedenums', FactOf('TSeParen'));
    FRec.Add('NEG: TSePlain (before any switch) carries nothing', FactOf('TSePlain') = '', FactOf('TSePlain'));
    FRec.Add('NEG: TSeAfter (after $SCOPEDENUMS OFF) carries nothing', FactOf('TSeAfter') = '', FactOf('TSeAfter'));
    FRec.Add('NEG: TSeIfdef (ON only in an inactive IFDEF branch) carries nothing', FactOf('TSeIfdef') = '', FactOf('TSeIfdef'));
    FRec.Add('NEG: TSeComment (ON only inside comments) carries nothing', FactOf('TSeComment') = '', FactOf('TSeComment'));

    // PRECONDITIONS
    FRec.Add('A_CONST csOne binds to the unit const', BindOf(L('A_CONST'), 'csOne') = 'const:uSeUse.csOne', BindOf(L('A_CONST'), 'csOne'));
    FRec.Add('A_VAR csTwo binds to the unit var', TRegEx.IsMatch(BindOf(L('A_VAR'), 'csTwo'), '^(var|variable):uSeUse\.csTwo$'), BindOf(L('A_VAR'), 'csTwo'));
    FRec.Add('A_ANCFIELD csThree binds to the ANCESTOR field', TRegEx.IsMatch(BindOf(L('A_ANCFIELD'), 'csThree'), '^field:uSeBase\.TSeBase\.csThree$'), BindOf(L('A_ANCFIELD'), 'csThree'));
    FRec.Add('A_ANCPROP csProp binds to the ANCESTOR property', TRegEx.IsMatch(BindOf(L('A_ANCPROP'), 'csProp'), '^property:uSeBase\.TSeBase\.csProp$'), BindOf(L('A_ANCPROP'), 'csProp'));
    FRec.Add('A_FIELD csFour binds to the own field', TRegEx.IsMatch(BindOf(L('A_FIELD'), 'csFour'), '^field:uSeUse\.TSeDerived\.csFour$'), BindOf(L('A_FIELD'), 'csFour'));
    FRec.Add('A_LOCAL csFive binds to the local', BindOf(L('A_LOCAL'), 'csFive').StartsWith('local_var:'), BindOf(L('A_LOCAL'), 'csFive'));
    FRec.Add('B_UNBOUND csSix is NOT bound (E14 decline)', BindOf(L('B_UNBOUND'), 'csSix') = 'NULL', BindOf(L('B_UNBOUND'), 'csSix'));
    FRec.Add('N_ALIAS csAlias binds to the aliasing const', BindOf(L('N_ALIAS'), 'csAlias') = 'const:uSeTypes.csAlias', BindOf(L('N_ALIAS'), 'csAlias'));
    FRec.Add('N_UNPREFIXED_BOUND Left binds to the ancestor property', BindOf(L('N_UNPREFIXED_BOUND'), 'Left') = 'property:uSeBase.TSeBase.Left', BindOf(L('N_UNPREFIXED_BOUND'), 'Left'));
    FRec.Add('A_SAMETYPE_PROP Client binds to the TSeAlign-typed property', BindOf(L('A_SAMETYPE_PROP'), 'Client') = 'property:uSeBase.TSeBase.Client', BindOf(L('A_SAMETYPE_PROP'), 'Client'));
    FRec.Add('A_ENUMTARGET Top binds to the Integer property', BindOf(L('A_ENUMTARGET'), 'Top') = 'property:uSeBase.TSeBase.Top', BindOf(L('A_ENUMTARGET'), 'Top'));
    FRec.Add('N_UNBOUND_OTHER csWith (under an untypable with) is NOT bound', BindOf(L('N_UNBOUND_OTHER'), 'csWith') = 'NULL', BindOf(L('N_UNBOUND_OTHER'), 'csWith'));
    FRec.Add('N_INACTIVE: the index has no ref in the inactive branch', BindOf(L('N_INACTIVE'), 'csSeven') = '<no ref>', BindOf(L('N_INACTIVE'), 'csSeven'));

    // (a) WARNING
    for var T: string in TAGS_A do
    begin
      var H: TArray<string>:= HitAt(OnOut, T);
      FRec.Add(T + ' fires exactly once, as a warning naming the enum value',
        (Length(H) = 1) and H[0].Contains('warning') and TRegEx.IsMatch(H[0], 'TSe(Color|Align)\.'), Joined(H));
    end;
    var HC: TArray<string>:= HitAt(OnOut, 'A_CONST');
    FRec.Add('A_CONST message names what it binds to and the meant value',
      (Length(HC) = 1) and TRegEx.IsMatch(HC[0], 'uSeUse\.csOne \(const\)') and HC[0].Contains('write TSeColor.csOne'), Joined(HC));

    // (b) HINT
    for var T: string in TAGS_B do
    begin
      var H: TArray<string>:= HitAt(OnOut, T);
      FRec.Add(T + ' fires exactly once, as a hint', (Length(H) = 1) and H[0].Contains('hint'), Joined(H));
    end;
    var HB: TArray<string>:= HitAt(OnOut, 'B_UNBOUND');
    FRec.Add('B_UNBOUND message says write TSeColor.csSix and E2003', (Length(HB) = 1) and HB[0].Contains('write TSeColor.csSix') and HB[0].Contains('E2003'), Joined(HB));
    FRec.Add('single-file lint --rule agrees on an (a) and a (b) site', (Length(HitAt(FileOut, 'A_CONST')) = 1) and (Length(HitAt(FileOut, 'B_UNBOUND')) = 1));

    // NEGATIVE CONTROLS
    for var T: string in TAGS_N do
      FRec.Add(T + ' is SILENT', Length(HitAt(OnOut, T)) = 0);
    FRec.Add('total = the 13 positives, nothing else', Total = 13, 'got ' + IntToStr(Total));  // dl:ok magic-literal@9336 -- REVIEWED 2026-12-06 DTEST4D: expected fixture count / exit code / line number copied from the runner check

    // CATALOGUE + OFF SWITCH
    FRec.Add('rules --json lists enum-bare-read-scoped', Rules.Contains('"enum-bare-read-scoped"'));
    FRec.Add('a disabling config reports nothing', not OffOut.Contains('enum-bare-read-scoped'));
    FRec.Add('POSITIVE CONTROL: the off run still produced other findings', TRegEx.IsMatch(OffOut, ':\d+:\d+'), 'a silent run would pass the check above for the wrong reason');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds1EnumBareReadScopedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1EnumBareReadScopedTest.T1EnumBareReadScopedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>Every check id in the order the runner prints them.</summary>
function AllIds: TArray<string>;
begin
  Result:= ['TSeScoped (after $SCOPEDENUMS ON) carries scopedenums', 'TSeParen (the (*$ *) spelling, lower case) carries scopedenums',
    'NEG: TSePlain (before any switch) carries nothing', 'NEG: TSeAfter (after $SCOPEDENUMS OFF) carries nothing',
    'NEG: TSeIfdef (ON only in an inactive IFDEF branch) carries nothing', 'NEG: TSeComment (ON only inside comments) carries nothing',
    'A_CONST csOne binds to the unit const', 'A_VAR csTwo binds to the unit var', 'A_ANCFIELD csThree binds to the ANCESTOR field',
    'A_ANCPROP csProp binds to the ANCESTOR property', 'A_FIELD csFour binds to the own field', 'A_LOCAL csFive binds to the local',
    'B_UNBOUND csSix is NOT bound (E14 decline)', 'N_ALIAS csAlias binds to the aliasing const', 'N_UNPREFIXED_BOUND Left binds to the ancestor property',
    'A_SAMETYPE_PROP Client binds to the TSeAlign-typed property', 'A_ENUMTARGET Top binds to the Integer property',
    'N_UNBOUND_OTHER csWith (under an untypable with) is NOT bound', 'N_INACTIVE: the index has no ref in the inactive branch'];
  for var T: string in TAGS_A do
    Result:= Result + [T + ' fires exactly once, as a warning naming the enum value'];
  Result:= Result + ['A_CONST message names what it binds to and the meant value'];
  for var T: string in TAGS_B do
    Result:= Result + [T + ' fires exactly once, as a hint'];
  Result:= Result + ['B_UNBOUND message says write TSeColor.csSix and E2003', 'single-file lint --rule agrees on an (a) and a (b) site'];
  for var T: string in TAGS_N do
    Result:= Result + [T + ' is SILENT'];
  Result:= Result + ['total = the 13 positives, nothing else', 'rules --json lists enum-bare-read-scoped', 'a disabling config reports nothing',
    'POSITIVE CONTROL: the off run still produced other findings'];
end;

initialization
  TC4Registry.Add('T1EnumBareReadScopedCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4ds1EnumBareReadScopedTest);

end.
