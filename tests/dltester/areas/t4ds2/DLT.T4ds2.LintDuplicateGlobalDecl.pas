unit DLT.T4ds2.LintDuplicateGlobalDecl;

/// <summary>Twin of run_lint_duplicate_global_decl.ps1 (PLAN-coupling-census-and-duplicate-decls, owner request 2026-08-30): the same const, var, type, record or top-level routine declared in two units' interfaces is reported by lint-all ALWAYS (identical copies are still a hazard; a differing pair escalates the MESSAGE with DIFFER, never the severity), because Delphi resolves an unqualified name through the uses clause in reverse order. Controls: normalisation (integer vs Integer, `[1 .. 10]` vs `[1..10]`) is not a difference while a real size difference still escalates; a single declaration, an interface-vs-implementation pair, a class member const, a `- Copy.pas` twin and Delphi's `Register` are silent; a name in 8 units is reported once with the tail elided and the true unit count; a disabling config reports nothing while other findings remain.</summary>
/// <remarks>28 runner checks -> 28 tests, 1:1 (ids = the runner's Check names; -match is case-insensitive as in PowerShell). Fixtures: uDupA, uDupB and the "- Copy" twin in tests\dltester\areas\t4ds2\fixtures (dupdecl_*.txt), uMany1..8 generated; indexed through a scratch manifest with `index --all --config ... --only SecDup --jobs 1`; lint-all runs with a scratch --config (on / off). Every engine call is a SPAWNED engine. Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_duplicate_global_decl.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2LintDuplicateGlobalDeclTest = class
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
    procedure T1DupDeclCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds2.Common;

const
  IDS: array[0..27] of string = (
    'POSITIVE const: CDup is reported exactly once',
    'and the finding names BOTH declaring sites',
    'and it says the kind is a const',
    'POSITIVE var: gDup is reported',
    'and it says the kind is a var',
    'the identical pair is reported',
    'and says the declarations are identical',
    'and does NOT carry the differ escalation',
    'the differing pair is reported',
    'and DOES carry the differ escalation',
    'both stay at warning -- the escalation is textual only',
    'NORMALIZATION: integer vs Integer is reported, NOT escalated',
    'SPACING: [1 .. 10] vs [1..10] is reported, NOT escalated',
    'SPACING CONTROL: a REAL size difference still escalates',
    'SINGLE DECL: a name declared once is never reported',
    'SECTION: interface in one unit, implementation in the other -> SILENT',
    'CLASS MEMBER: a class const of the same name -> SILENT',
    'COPY: a - Copy.pas twin fabricates no duplicates',
    'TYPE: a duplicated array type is reported',
    'and a DIFFERING type declaration still escalates',
    'RECORD: a duplicated record is reported',
    'ROUTINE: a duplicated top-level procedure is reported',
    'REGISTER: Delphi''s registration protocol name -> SILENT',
    'CAP: a name in 8 units is reported once',
    'and the message ELIDES the tail instead of printing every site',
    'and it still states the true unit count',
    'a disabling config reports nothing',
    'POSITIVE CONTROL: the off run still produced other findings');

/// <summary>The runner's -match: a regex search, case-insensitive.</summary>
function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

procedure TDLT4ds2LintDuplicateGlobalDeclTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2dupdecl');
  try
    TT4s2.PutFix(Fx, 'dupdecl_uDupA.pas.txt', 'src\uDupA.pas');
    TT4s2.PutFix(Fx, 'dupdecl_uDupB.pas.txt', 'src\uDupB.pas');
    TT4s2.PutFix(Fx, 'dupdecl_uDupA - Copy.pas.txt', 'src\uDupA - Copy.pas');
    for var I: Integer:= 1 to 8 do  // dl:ok magic-literal@1f50 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
      Fx.Put('src\uMany' + IntToStr(I) + '.pas', 'unit uMany' + IntToStr(I) + ';'#10'interface'#10'const'#10'  CManySites = ' + IntToStr(I) + ';'#10'implementation'#10'end.'#10);
    var CfgOn: string:= Fx.P('on.json');
    var CfgOff: string:= Fx.P('off.json');
    TFile.WriteAllText(CfgOn, '{ "enabled": [ "duplicate-global-decl" ] }', TEncoding.ASCII);
    TFile.WriteAllText(CfgOff, '{ "disabled": [ "duplicate-global-decl" ] }', TEncoding.ASCII);
    var Manifest: string:= Fx.P('manifest.drag-lint.json');
    TFile.WriteAllText(Manifest, '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
      '  "indexes": { "outDir": "out", "sections": [ { "name": "SecDup", "db": "dup.sqlite", "include": ["src"] } ] }'#10'}', TEncoding.ASCII);
    var Db: string:= Fx.P('out\dup.sqlite');
    TT3.Go(Fx, ['index', '--all', '--config', Manifest, '--only', 'SecDup', '--jobs', '1']);
    var OnOut, OffOut: string;
    TDLProcess.PlainDefaults:= True;  { the subject is a run without --enable }
    try
      OnOut:= TT3.Go(Fx, ['lint-all', '--db', Db, '--config', CfgOn, '--quiet']).Both;
      OffOut:= TT3.Go(Fx, ['lint-all', '--db', Db, '--config', CfgOff, '--quiet']).Both;
    finally
      TDLProcess.PlainDefaults:= False;
    end;
    var Lines: TArray<string>:= nil;
    for var L: string in OnOut.Split([#10]) do
      if L.ToLower.Contains('duplicate-global-decl') then
        Lines:= Lines + [L];

    // DupFor: the finding lines that mention the name as a word
    var DupFor: TFunc<string, string>:=
      function(pName: string): string
      begin
        Result:= '';
        for var L: string in Lines do
          if Rx(L, '\b' + TRegEx.Escape(pName) + '\b') then
            Result:= Result + (if Result = '' then '' else #10) + L;
      end;
    var Cnt: TFunc<string, Integer>:=
      function(pName: string): Integer
      begin
        var T: string:= DupFor(pName);
        Result:= (if T = '' then 0 else Length(T.Split([#10])));
      end;

    var CDup: string:= DupFor('CDup');
    FRec.Add(IDS[0], Cnt('CDup') = 1, 'got ' + IntToStr(Cnt('CDup')) + ' line(s) of ' + IntToStr(Length(Lines)) + ' total');
    FRec.Add(IDS[1], Rx(CDup, 'uDupA\.pas') and Rx(CDup, 'uDupB\.pas'), 'one site alone does not tell the reader what collides with what');
    FRec.Add(IDS[2], Rx(CDup, 'const'), '');
    var GDup: string:= DupFor('gDup');
    FRec.Add(IDS[3], Cnt('gDup') = 1, 'got ' + IntToStr(Cnt('gDup')) + ' line(s)');
    FRec.Add(IDS[4], Rx(GDup, '\bvar\b'), '');
    var Same: string:= DupFor('CSame');
    var Diff: string:= DupFor('CDiff');
    FRec.Add(IDS[5], Cnt('CSame') = 1, 'got ' + IntToStr(Cnt('CSame')));
    FRec.Add(IDS[6], Rx(Same, 'identical'), '');
    FRec.Add(IDS[7], not Rx(Same, 'DIFFER'), 'an unconditional escalation would prove nothing');
    FRec.Add(IDS[8], Cnt('CDiff') = 1, 'got ' + IntToStr(Cnt('CDiff')));
    FRec.Add(IDS[9], Rx(Diff, 'DIFFER'), 'differing declarations are the strictly worse case and must read that way');
    FRec.Add(IDS[10], Rx(Same, '\[warning\]') and Rx(Diff, '\[warning\]'), '');
    FRec.Add(IDS[11], (Cnt('CNorm') = 1) and not Rx(DupFor('CNorm'), 'DIFFER'), 'RED means the value compare is raw-string -- the tbltdistrcount lesson');
    FRec.Add(IDS[12], (Cnt('TSpaceArr') = 1) and not Rx(DupFor('TSpaceArr'), 'DIFFER'), 'RED means spacing around a range operator reads as a semantic difference');
    var DupArr: string:= DupFor('TDupArr');
    FRec.Add(IDS[13], Rx(DupArr, 'DIFFER'), 'if this goes RED with the one above GREEN, NormSig now normalises away real differences');
    FRec.Add(IDS[14], Cnt('COnlyHere') = 0, '');
    FRec.Add(IDS[15], Cnt('gImplOnly') = 0, 'an implementation const is not exported, so nothing collides');
    FRec.Add(IDS[16], Cnt('CMember') = 0, 'RED means the parent gate is gone and every class const collides');
    FRec.Add(IDS[17], Cnt('CCopyOnly') = 0, 'and CDup above is the positive control for this same run');
    FRec.Add(IDS[18], Cnt('TDupArr') = 1, 'got ' + IntToStr(Cnt('TDupArr')));
    FRec.Add(IDS[19], Rx(DupArr, 'DECLARATIONS DIFFER'), 'array [1..10] vs array [1..20] is the ORM3 TARecTDistr shape');
    FRec.Add(IDS[20], Cnt('TDupRec') = 1, 'got ' + IntToStr(Cnt('TDupRec')));
    FRec.Add(IDS[21], Cnt('DupProc') = 1, 'got ' + IntToStr(Cnt('DupProc')));
    FRec.Add(IDS[22], Cnt('Register') = 0, 'every design-time unit must declare `procedure Register`; ORM3 has 134 of them');
    var Many: string:= DupFor('CManySites');
    FRec.Add(IDS[23], Cnt('CManySites') = 1, 'got ' + IntToStr(Cnt('CManySites')));
    FRec.Add(IDS[24], Rx(Many, 'and \d+ more'), 'RED means one finding can render an unreadable wall of paths again');
    FRec.Add(IDS[25], Rx(Many, 'in 8 units'), 'the cap must shorten the ENUMERATION, never the count the reader acts on');
    FRec.Add(IDS[26], not Rx(OffOut, 'duplicate-global-decl'), '');
    FRec.Add(IDS[27], Rx(OffOut, ':\d+:\d+'), 'a silent run would pass the check above for the wrong reason');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds2LintDuplicateGlobalDeclTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2LintDuplicateGlobalDeclTest.T1DupDeclCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DupDeclCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds2LintDuplicateGlobalDeclTest);

end.
