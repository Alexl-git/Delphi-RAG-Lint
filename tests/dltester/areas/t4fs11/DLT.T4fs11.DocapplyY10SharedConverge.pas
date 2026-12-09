unit DLT.T4fs11.DocapplyY10SharedConverge;

/// <summary>Twin of run_v1511_DOCAPPLY_y10_shared_converge.ps1: autodoc of a `dl:shared` unit converges whichever project runs last (DOC-10 second cause: the foreign-symbol summary demotion depended on which project's index was asking). After ToolTwo, ToolOne, ToolTwo, ToolOne apply, both dry runs have nothing to document, the shared unit carries the harvested summary, and the same comment on an UNMARKED unit is still demoted (the rule did not just vanish).</summary>
/// <remarks>Twin of run_v1511_DOCAPPLY_y10_shared_converge.ps1. 6 checks as the runner (2 setup index, 2 CONVERGE dry runs, SUMMARY, CONTROL), each loop label has one case per project in the runner's order; same four-apply sequence, same re-index of both projects before the dry runs. Hermetic: two fixture projects sharing one unit, scratch DBs. Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_DOCAPPLY_y10_shared_converge.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11DocapplyY10SharedConvergeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1SharedConvergeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdSetupOne = 'setup: ToolOne index built';
  IdSetupTwo = 'setup: ToolTwo index built';
  IdConvOne = 'CONVERGE ToolOne dry run has nothing to document';
  IdConvTwo = 'CONVERGE ToolTwo dry run has nothing to document';
  IdSummary = 'SUMMARY the shared unit carries the harvested summary';
  IdControl = 'CONTROL the unmarked unit still demotes it (no summary from the comment)';
  ApplyRounds = 4;
  Comment ='// Path used by ToolOne.exe and the other tool when no local file is found.';

function CrLfText(const pLines: array of string): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  try
    for var L: string in pLines do
      B.Append(L).Append(#13#10);
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;

procedure TDLT4fs11DocapplyY10SharedConvergeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-y10shared');
  try
    TDirectory.CreateDirectory(Fx.P('app\_D-RAG'));
    var Shared: string:= Fx.P('app\uShared.pas');
    var Own: string:= Fx.P('app\uOwn.pas');
    // the runner's body puts `implementation` after the declaration; keep the unit shape exactly
    TFile.WriteAllText(Shared, CrLfText(['unit uShared;   // dl:shared ToolOne, ToolTwo', 'interface', 'function SharedPath: string;', 'implementation',
      Comment, 'function SharedPath: string;', 'begin', '  Result := ''x'';', 'end;', 'end.']), TEncoding.ASCII);
    TFile.WriteAllText(Own, CrLfText(['unit uOwn;', 'interface', 'function OwnPath: string;', 'implementation', Comment, 'function OwnPath: string;',
      'begin', '  Result := ''x'';', 'end;', 'end.']), TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('app\ToolOne.dpr'), CrLfText(['program ToolOne;', 'uses', '  uShared in ''uShared.pas'',', '  uOwn in ''uOwn.pas'';',
      'begin', '  Writeln(SharedPath + OwnPath);', 'end.']), TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('app\ToolTwo.dpr'), CrLfText(['program ToolTwo;', 'uses', '  uShared in ''uShared.pas'';', 'begin', '  Writeln(SharedPath);',
      'end.']), TEncoding.ASCII);
    var P1: string:= Fx.P('app\ToolOne.dpr');
    var P2: string:= Fx.P('app\ToolTwo.dpr');
    var D1: string:= TT4fDb.Guard(Fx.P('app\_D-RAG\ToolOne.sqlite'));
    var D2: string:= TT4fDb.Guard(Fx.P('app\_D-RAG\ToolTwo.sqlite'));

    var X1: Integer:= TT3.Go(Fx, ['index', '--project', P1, '--db', D1]).ExitCode;
    FRec.Add(IdSetupOne, X1 = 0, 'exit ' + IntToStr(X1));
    var X2: Integer:= TT3.Go(Fx, ['index', '--project', P2, '--db', D2]).ExitCode;
    FRec.Add(IdSetupTwo, X2 = 0, 'exit ' + IntToStr(X2));

    for var K: Integer:= 0 to ApplyRounds - 1 do
      if Odd(K) then
        TT3.Go(Fx, ['document', '--project', P1, '--db', D1, '--apply', '--reindex', '--no-backup'])
      else
        TT3.Go(Fx, ['document', '--project', P2, '--db', D2, '--apply', '--reindex', '--no-backup']);
    TT3.Go(Fx, ['index', '--project', P1, '--db', D1]);
    TT3.Go(Fx, ['index', '--project', P2, '--db', D2]);

    var Dry1: string:= TT3.Go(Fx, ['document', '--project', P1, '--db', D1]).Both;
    FRec.Add(IdConvOne, not TRegEx.IsMatch(Dry1, '^File:', [roMultiLine]), Dry1);
    var Dry2: string:= TT3.Go(Fx, ['document', '--project', P2, '--db', D2]).Both;
    FRec.Add(IdConvTwo, not TRegEx.IsMatch(Dry2, '^File:', [roMultiLine]), Dry2);

    var St: string:= TFile.ReadAllText(Shared, TEncoding.ASCII);
    FRec.Add(IdSummary, TRegEx.IsMatch(St, '<summary><!-- drag-lint:auto sum -->Path used by ToolOne', [roIgnoreCase]), 'shared unit has no harvested summary');
    var Ot: string:= TFile.ReadAllText(Own, TEncoding.ASCII);
    FRec.Add(IdControl, not TRegEx.IsMatch(Ot, '<summary>[^\r\n]*Path used by ToolOne', [roIgnoreCase]), 'the demotion vanished from the unmarked unit');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs11DocapplyY10SharedConvergeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11DocapplyY10SharedConvergeTest.T1SharedConvergeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SharedConvergeCheck', [IdSetupOne, IdSetupTwo, IdConvOne, IdConvTwo, IdSummary, IdControl]);
  TDUnitX.RegisterTestFixture(TDLT4fs11DocapplyY10SharedConvergeTest);

end.
