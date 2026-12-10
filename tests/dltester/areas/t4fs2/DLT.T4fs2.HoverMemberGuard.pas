unit DLT.T4fs2.HoverMemberGuard;

/// <summary>Twin of run_hover_member_guard.ps1 (owner report 2026-08-18): LSP textDocument/hover on a MEMBER reached through a variable
/// (`Holder.Assign(Src)`) describes that member of its OWNING type (THolderBase, parameter ASource) and not one of three same-named decoys
/// declared before it; the same through a separate "library-Win64.sqlite" store (project db first), with the caret at the first / last char
/// of the identifier, a positive control (a unique member name) and a negative control (the trailing semicolon resolves nothing).</summary>
/// <remarks>One test per Check line of the runner (17). The "library" is a FIXTURE db named library-Win64.sqlite inside a TC4Fx scratch folder
/// (as the runner), never the platform library; every lsp session is the scripted stdin-from-file shape (TS2.HoverAt) and
/// DRAGLINT_CONTEXT_DEFAULTS points at a missing file for the cross-store case, restored afterwards. Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hover_member_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2HoverMemberGuardTest = class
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
    procedure T1HoverMemberGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  DLT.T4fs2.Common;

const
  LIB_UNIT = '''
    unit HoverLib;

    interface

    type
      TDecoyOne = class
      public
        procedure Assign(ADecoyOne: Integer);
      end;

      TDecoyTwo = class
      public
        procedure Assign(ADecoyTwo: string);
      end;

      TDecoyThree = class
      public
        procedure Assign(ADecoyThree: Boolean);
      end;

      TSourceThing = class
      public
        SourceMark: Integer;
      end;

      THolderBase = class
      public
        procedure Assign(ASource: TSourceThing);
      end;

      THolder = class(THolderBase)
      public
        procedure UniqueMemberNameZZ;
      end;

    implementation

    procedure TDecoyOne.Assign(ADecoyOne: Integer);
    begin
    end;

    procedure TDecoyTwo.Assign(ADecoyTwo: string);
    begin
    end;

    procedure TDecoyThree.Assign(ADecoyThree: Boolean);
    begin
    end;

    procedure THolderBase.Assign(ASource: TSourceThing);
    begin
    end;

    procedure THolder.UniqueMemberNameZZ;
    begin
    end;

    end.
    ''';
  APP_UNIT = '''
    unit HoverApp;

    interface

    procedure UseHolder;

    implementation

    uses
      HoverLib;

    procedure UseHolder;
    var
      Holder: THolder;
      Src: TSourceThing;
    begin
      Holder.Assign(Src);
      Holder.UniqueMemberNameZZ;
    end;

    end.
    ''';
  NO_REPLY = '<no-reply>';
  ENV_DEFAULTS = 'DRAGLINT_CONTEXT_DEFAULTS';
  MID_IDENT = 3;
  MID_UNIQ = 5;

function LineIndexOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I);
end;

function Got(const pValue: string): string;
begin
  Result:= 'got: [' + pValue + ']';
end;

function Useful(const pHover: string): Boolean;
begin
  Result:= (pHover <> '') and (pHover <> NO_REPLY);
end;

procedure TDLT4fs2HoverMemberGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2hmg');
  SetEnvironmentVariable(ENV_DEFAULTS, nil);
  try
    Fx.Put('lib\HoverLib.pas', LIB_UNIT);
    Fx.Put('app\HoverApp.pas', APP_UNIT);
    var AppFile: string:= Fx.P('app\HoverApp.pas');
    var Lines: TArray<string>:= Fx.Text('app\HoverApp.pas').Replace(#13#10, #10).Split([#10]);
    var AssignLine: Integer:= LineIndexOf(Lines, 'Holder.Assign(Src);');
    var AssignCol: Integer:= Lines[AssignLine].IndexOf('Assign') + MID_IDENT;
    var UniqLine: Integer:= LineIndexOf(Lines, 'Holder.UniqueMemberNameZZ;');
    var UniqCol: Integer:= Lines[UniqLine].IndexOf('UniqueMemberNameZZ') + MID_UNIQ;
    FRec.Add('located the "Holder.Assign(Src);" probe', AssignLine >= 0, 'line0=' + IntToStr(AssignLine) + ' col0=' + IntToStr(AssignCol));
    FRec.Add('located the "Holder.UniqueMemberNameZZ;" probe', UniqLine >= 0, 'line0=' + IntToStr(UniqLine) + ' col0=' + IntToStr(UniqCol));
    if (AssignLine < 0) or (UniqLine < 0) then
      Exit;
    // ---- case 1: single index holding everything
    var Db1: string:= Fx.P('both.sqlite');
    TS2.Index(Fx, Fx.Work, Db1);
    FRec.Add('built the combined index', FileExists(Db1));
    var H1: string:= TS2.HoverAt(Fx, [Db1], AppFile, AssignLine, AssignCol);
    FRec.Add('hover returned something at all', Useful(H1), Got(H1));
    FRec.Add('names the OWNING type THolderBase', TS2.Rx(H1, 'THolderBase'), Got(H1));
    FRec.Add('shows the real parameter ASource', TS2.Rx(H1, 'ASource'), Got(H1));
    FRec.Add('did NOT resolve to a decoy Assign', not TS2.Rx(H1, 'TDecoyOne') and not TS2.Rx(H1, 'TDecoyTwo') and not TS2.Rx(H1, 'TDecoyThree'), Got(H1));
    FRec.Add('did not report a decoy parameter', not TS2.Rx(H1, 'ADecoyOne') and not TS2.Rx(H1, 'ADecoyTwo') and not TS2.Rx(H1, 'ADecoyThree'), Got(H1));
    // ---- case 2: declaring type in a DIFFERENT index (named library-Win64.sqlite, a fixture)
    SetEnvironmentVariable(ENV_DEFAULTS, PChar(Fx.P('no-defaults.json')));
    var DbL: string:= Fx.P('library-Win64.sqlite');
    var DbA: string:= Fx.P('app.sqlite');
    TS2.Index(Fx, Fx.P('lib'), DbL);
    TS2.Index(Fx, Fx.P('app'), DbA);
    FRec.Add('built both split indexes', FileExists(DbL) and FileExists(DbA));
    var H2: string:= TS2.HoverAt(Fx, [DbA, DbL], AppFile, AssignLine, AssignCol);
    FRec.Add('cross-store hover returned something', Useful(H2), Got(H2));
    FRec.Add('cross-store names THolderBase', TS2.Rx(H2, 'THolderBase'), Got(H2));
    FRec.Add('cross-store did NOT resolve to a decoy', not TS2.Rx(H2, 'TDecoy'), Got(H2));
    // ---- case 3: caret at the START and at the END of the identifier
    var StartCol: Integer:= Lines[AssignLine].IndexOf('Assign');
    var EndCol: Integer:= StartCol + Length('Assign') - 1;
    var HStart: string:= TS2.HoverAt(Fx, [Db1], AppFile, AssignLine, StartCol);
    var HEnd: string:= TS2.HoverAt(Fx, [Db1], AppFile, AssignLine, EndCol);
    FRec.Add('hover at the first char resolves THolderBase', TS2.Rx(HStart, 'THolderBase'), Got(HStart));
    FRec.Add('hover at the last char resolves THolderBase', TS2.Rx(HEnd, 'THolderBase'), Got(HEnd));
    // ---- case 4: POSITIVE CONTROL
    var H4: string:= TS2.HoverAt(Fx, [Db1], AppFile, UniqLine, UniqCol);
    FRec.Add('unique member hover returns content', Useful(H4), Got(H4));
    FRec.Add('unique member names UniqueMemberNameZZ', TS2.Rx(H4, 'UniqueMemberNameZZ'), Got(H4));
    // ---- case 5: NEGATIVE CONTROL
    var H5: string:= TS2.HoverAt(Fx, [Db1], AppFile, AssignLine, Length(Lines[AssignLine]) - 1);
    FRec.Add('hovering the trailing semicolon yields no symbol', (H5 = '') or not TS2.Rx(H5, 'THolderBase'), Got(H5));
  finally
    SetEnvironmentVariable(ENV_DEFAULTS, nil);
    Fx.Free;
  end;
end;

procedure TDLT4fs2HoverMemberGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2HoverMemberGuardTest.T1HoverMemberGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1HoverMemberGuardCheck', [
    'located the "Holder.Assign(Src);" probe', 'located the "Holder.UniqueMemberNameZZ;" probe', 'built the combined index',
    'hover returned something at all', 'names the OWNING type THolderBase', 'shows the real parameter ASource',
    'did NOT resolve to a decoy Assign', 'did not report a decoy parameter', 'built both split indexes', 'cross-store hover returned something',
    'cross-store names THolderBase', 'cross-store did NOT resolve to a decoy', 'hover at the first char resolves THolderBase',
    'hover at the last char resolves THolderBase', 'unique member hover returns content', 'unique member names UniqueMemberNameZZ',
    'hovering the trailing semicolon yields no symbol']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2HoverMemberGuardTest);

end.
