unit DLT.T4fS10.LintDirSkipsBeforeParse;

/// <summary>Twin of run_lint_dir_skips_before_parse.ps1: `lint &lt;dir&gt;` must skip a non-member file BEFORE parsing it, not merely drop its findings afterwards. The non-member is made impossible to read (an exclusive lock): a working pre-parse scope never opens it (silence), an inert filter opens it and prints `SKIP &lt;path&gt;: ...`; the members must still be linted (bare-except on uMemberA) and with no --db the walk is unscoped and lints the loose file.</summary>
/// <remarks>6 checks as the runner (1:1), run once in SetupFixture. Two project members, one loose unit and a .dpr are written into a scratch folder (UTF-8 without BOM, CRLF) and indexed by the spawned private engine; the lock is a TFileStream with fmShareExclusive held during the locked run. Category t4fS10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_dir_skips_before_parse.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10LintDirSkipsBeforeParseTest = class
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
    procedure T1LintDirSkipsBeforeParseCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T4f.Common,
  DLT.T4fS10.Common;

procedure TDLT4fS10LintDirSkipsBeforeParseTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fS10-dirskip');
  try
    var Work: string:= Fx.Work;
    TDirectory.CreateDirectory(TPath.Combine(Work, '_D-RAG'));
    var Utf8: TEncoding:= TUTF8Encoding.Create(False);
    try
      TFile.WriteAllText(TPath.Combine(Work, 'uMemberA.pas'), 'unit uMemberA;'#13#10'interface'#13#10'procedure MemberAThing;'#13#10'implementation'#13#10'procedure MemberAThing;'#13#10'begin'#13#10 +
        '  try'#13#10'    MemberAThing;'#13#10'  except'#13#10'  end;'#13#10'end;'#13#10'end.'#13#10, Utf8);
      TFile.WriteAllText(TPath.Combine(Work, 'uMemberB.pas'), 'unit uMemberB;'#13#10'interface'#13#10'procedure MemberBThing;'#13#10'implementation'#13#10'procedure MemberBThing;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10, Utf8);
      var Loose: string:= TPath.Combine(Work, 'uLooseNotAMember.pas');
      TFile.WriteAllText(Loose, 'unit uLooseNotAMember;'#13#10'interface'#13#10'procedure LooseThing;'#13#10'implementation'#13#10'procedure LooseThing;'#13#10'begin'#13#10 +
        '  try'#13#10'    LooseThing;'#13#10'  except'#13#10'  end;'#13#10'end;'#13#10'end.'#13#10, Utf8);
      TFile.WriteAllText(TPath.Combine(Work, 'App.dpr'), 'program App;'#13#10'uses'#13#10'  uMemberA in ''uMemberA.pas'','#13#10'  uMemberB in ''uMemberB.pas'';'#13#10'begin'#13#10'end.'#13#10, Utf8);

      var Db: string:= TT4fDb.Guard(TPath.Combine(Work, '_D-RAG\App.sqlite'));
      TT4S10.Eng(['index', '--project', TPath.Combine(Work, 'App.dpr'), '--db', Db], Work);

      // 1. PRECONDITION: unlocked, the run is clean and the loose file is not reported
      var Out1: string:= TT4S10.Eng(['lint', Work, '--db', Db], Work).Both;
      FRec.Add('PRECONDITION: an ordinary run reports no FINDING for the non-member', not TT4S10.Rx(Out1, 'uLooseNotAMember\.pas:\d+:\d+'),
        'the post-hoc finding filter is not working either -- fix that first');
      FRec.Add('PRECONDITION: and it does not SKIP-error on anything', not TT4S10.Rx(Out1, 'SKIP '), 'unexpected SKIP in a clean run');

      // 2. THE DEFECT: lock the non-member so it CANNOT be read
      var Fs: TFileStream:= TFileStream.Create(Loose, fmOpenRead or fmShareExclusive);
      try
        FRec.Add('the non-member is genuinely locked (fixture integrity)', Fs <> nil);
        var Out2: string:= TT4S10.Eng(['lint', Work, '--db', Db], Work).Both;
        var SkipHit: string:= '';
        var M: TMatch:= TRegEx.Match(Out2, '^\s*(SKIP\s[^\r\n]*)', [roMultiLine, roIgnoreCase]);
        if M.Success then SkipHit:= M.Groups[1].Value;
        FRec.Add('a LOCKED non-member produces no SKIP error -- it was never opened', not TT4S10.Rx(SkipHit, 'uLooseNotAMember'),
          'RED: the walk parsed a file outside the project closure -- WalkClosure got a nil store, so the pre-parse filter is inert. Offending line: ''' + SkipHit + '''');
        // 3. CONTROL: the members must STILL be linted while the loose file is locked
        FRec.Add('CONTROL: the members are still linted (bare-except fires on uMemberA)', TT4S10.Rx(Out2, 'uMemberA'), 'the walk skipped the project members too -- the filter is now over-scoping');
      finally
        Fs.Free;
      end;

      // 4. CONTROL: with NO --db there is no closure; the unscoped walk lints the loose file
      var Out4: string:= TT4S10.Eng(['lint', Work], Work).Both;
      FRec.Add('CONTROL: with no --db the walk is unscoped and still lints the loose file', TT4S10.Rx(Out4, 'uLooseNotAMember\.pas:\d+:\d+'),
        'an absent store must mean "no scope", never "empty scope"');
    finally
      Utf8.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fS10LintDirSkipsBeforeParseTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10LintDirSkipsBeforeParseTest.T1LintDirSkipsBeforeParseCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintDirSkipsBeforeParseCheck', ['PRECONDITION: an ordinary run reports no FINDING for the non-member', 'PRECONDITION: and it does not SKIP-error on anything',
    'the non-member is genuinely locked (fixture integrity)', 'a LOCKED non-member produces no SKIP error -- it was never opened',
    'CONTROL: the members are still linted (bare-except fires on uMemberA)', 'CONTROL: with no --db the walk is unscoped and still lints the loose file']);
  TDUnitX.RegisterTestFixture(TDLT4fS10LintDirSkipsBeforeParseTest);

end.
