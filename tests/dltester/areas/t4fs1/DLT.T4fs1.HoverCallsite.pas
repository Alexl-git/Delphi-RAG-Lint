unit DLT.T4fs1.HoverCallsite;

/// <summary>Twin of run_hover_callsite.ps1: LSP hover at a QUALIFIED call site (`TZzzGroup.Create(42)`) must resolve the Create of the named type (AValue parameter), not an unrelated same-named constructor (TAaaThing.Create, carrying a doc comment and sorting first).</summary>
/// <remarks>Same 6 checks as the runner (1:1): fixture db built, frames built (the runner generated them with python; here they are built in Delphi, no interpreter), resolves TZzzGroup.Create, shows AValue, does not show the WRONG hit, does not resolve TAaaThing. The frame stream is the runner's: initialize (id 1), hover (id 2), exit notification; stdin from a file, spawned engine, the assertions read the raw stdout. Category t4fs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hover_callsite.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs1')]
  TDLT4fs1HoverCallsiteTest = class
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
    procedure T1HoverCallsiteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  Src =
    'unit HoverCallSite;'#10#10'interface'#10#10'type'#10'  TAaaThing = class'#10'  public'#10 +
    '    /// <summary>WRONG hit: alphabetically-first Create that must NOT be shown.</summary>'#10'    constructor Create;'#10'  end;'#10#10 +
    '  TZzzGroup = class'#10'  public'#10'    constructor Create(AValue: Integer);'#10'  end;'#10#10'procedure UseIt;'#10#10'implementation'#10#10 +
    'constructor TAaaThing.Create;'#10'begin'#10'end;'#10#10'constructor TZzzGroup.Create(AValue: Integer);'#10'begin'#10'end;'#10#10'procedure UseIt;'#10 +
    'var'#10'  G: TZzzGroup;'#10'begin'#10'  G := TZzzGroup.Create(42);'#10'end;'#10#10'end.'#10;

procedure TDLT4fs1HoverCallsiteTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs1-hcs');
  try
    Fx.Put('HoverCallSite.pas', Src);
    FRec.Add('fixture db built', (TT4s1.Idx(Fx, Fx.Work, '') = 0) and TFile.Exists(Fx.Db));
    var Ln: Integer:= TT4s1.LineOf(Src, 'G := TZzzGroup.Create(42);');
    var Col: Integer:= Src.Replace(#10, #13#10).Split([#13#10])[Ln - 1].IndexOf('Create') + 2;
    var Uri: string:= 'file:///' + Fx.P('HoverCallSite.pas').Replace('\', '/');
    var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"capabilities":{}}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(2, 'textDocument/hover', TT4fRpc.PosParams(Uri, Ln - 1, Col))) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));
    FRec.Add('lsp frames generated', (Ln > 0) and (Stdin <> ''));
    var R: TT4fRpcResult:= TT4fRpc.Script(TT3.Exe, ['lsp', '--db', TT4fDb.Guard(Fx.Db)], Stdin, Fx.Work, True);
    try
      var Out: string:= R.Proc.StdOut;
      FRec.Add('resolves TZzzGroup.Create', TRegEx.IsMatch(Out, 'TZzzGroup\.Create'), Out);
      FRec.Add('shows the AValue param', TRegEx.IsMatch(Out, 'AValue'));
      FRec.Add('does NOT show the wrong Create', not TRegEx.IsMatch(Out, 'WRONG hit'), 'still resolving TAaaThing.Create');
      FRec.Add('does NOT resolve TAaaThing', not TRegEx.IsMatch(Out, 'TAaaThing\.Create'));
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs1HoverCallsiteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs1HoverCallsiteTest.T1HoverCallsiteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HoverCallsiteCheck', ['fixture db built', 'lsp frames generated', 'resolves TZzzGroup.Create', 'shows the AValue param',
    'does NOT show the wrong Create', 'does NOT resolve TAaaThing']);
  TDUnitX.RegisterTestFixture(TDLT4fs1HoverCallsiteTest);

end.
