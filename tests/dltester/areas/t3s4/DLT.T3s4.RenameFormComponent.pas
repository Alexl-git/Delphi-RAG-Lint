unit DLT.T3s4.RenameFormComponent;

/// <summary>Twin of run_rename_form_component.ps1 (21 of its 21 checks; the 4 load-proof checks were added at parity by PS25-11). E-RENAME-FORM-COMPONENT (wave 146): renaming a component (a published field of a form class) rewrites the form file too: `object Name: TType`, `inherited Name: TType`, `Prop = Name`, `Prop = DM.Name`, a plain `Prop = ( Name ... )` list item; a same-named component of an unrelated form stays; what the shape cannot tell apart (a component overridden under an `inline`, a published property) still refuses [dfm-name-unbound].</summary>
/// <remarks>The load proof (PS25-11): "f5 builds", "f5 every form loads; each FocusControl and the cross-form menu bound", "pc1 a field renamed without its form compiles" and "pc1 and the field is nil at run time" compile FcLoad.dpr with dcc64 (under the DLTester dcc gate, TT4eDcc.Slot) and RUN it; without rsvars.bat they SKIP as the runner does. The plan and the bytes are the runner's (it sets DRAGLINT_RENAME_TEST_UNGATED=1 for the WHOLE script, plans included: without the seam a plan with --library-db none refuses [no-library]; so does this twin for the whole fixture). Spawned hermetic engine. Category t3s4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_form_component.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s4')]
  TDLT3s4RenameFormComponentTest = class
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
    procedure T1RenameFormComponentCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.IOUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T3s4.Common;

type
  /// <summary>One lab: the scratch fixture, its source folder and index DB.</summary>
  TFc = record
    Fx: TC4Fx;
    Src: string;
    Db: string;
  end;

/// <summary>One fixture file of the runner's $Files table.</summary>
function FileText(const pName: string): string;
begin
  if pName = 'FcMod.pas' then
    Result:= TT3s4.Lines(['unit FcMod;', '', 'interface', '', 'uses', '  System.Classes, Vcl.Menus;', '', 'type', '  TFcMod = class(TDataModule)', '    Pop: TPopupMenu;', '  end;', '', 'implementation', '', '{$R *.dfm}', '', 'end.'])
  else if pName = 'FcMod.dfm' then
    Result:= TT3s4.Lines(['object FcModule: TFcMod', '  object Pop: TPopupMenu', '  end', 'end'])
  else if pName = 'FcMain.pas' then
    Result:= TT3s4.Lines(['unit FcMain;', '', 'interface', '', 'uses', '  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;', '', 'type', '  TFcForm = class(TForm)',
      '    BtnGo: TButton;', '    Lbl: TLabel;', '  private', '    FWeight: Integer;', '  published', '    property Weight: Integer read FWeight write FWeight;', '  end;', '', 'implementation', '', '{$R *.dfm}', '', 'end.'])
  else if pName = 'FcMain.dfm' then
    Result:= TT3s4.Lines(['object FcForm: TFcForm', '  Caption = ''BtnGo stays''', '  PopupMenu = FcModule.Pop', '  Weight = 3', '  object BtnGo: TButton', '    Caption = ''Go''', '  end',
      '  object Lbl: TLabel', '    FocusControl = BtnGo', '  end', 'end'])
  else if pName = 'FcKid.pas' then
    Result:= TT3s4.Lines(['unit FcKid;', '', 'interface', '', 'uses', '  FcMain;', '', 'type', '  TFcKid = class(TFcForm)', '  end;', '', 'implementation', '', '{$R *.dfm}', '', 'end.'])
  else if pName = 'FcKid.dfm' then
    Result:= TT3s4.Lines(['inherited FcKid: TFcKid', '  inherited BtnGo: TButton', '    Caption = ''Kid''', '  end', 'end'])
  else if pName = 'FcOther.pas' then
    Result:= TT3s4.Lines(['unit FcOther;', '', 'interface', '', 'uses', '  System.Classes, Vcl.Forms, Vcl.StdCtrls;', '', 'type', '  TFcOther = class(TForm)', '    BtnGo: TButton;', '    Lbl2: TLabel;', '  end;', '',
      'implementation', '', '{$R *.dfm}', '', 'end.'])
  else if pName = 'FcOther.dfm' then
    Result:= TT3s4.Lines(['object FcOther: TFcOther', '  object BtnGo: TButton', '    Caption = ''Other''', '  end', '  object Lbl2: TLabel', '    FocusControl = BtnGo', '  end', 'end'])
  else if pName = 'FcFrame.pas' then
    Result:= TT3s4.Lines(['unit FcFrame;', '', 'interface', '', 'uses', '  System.Classes, Vcl.Forms, Vcl.StdCtrls;', '', 'type', '  TFcFrame = class(TFrame)', '    BtnF: TButton;', '    BtnL: TButton;', '  end;', '',
      'implementation', '', '{$R *.dfm}', '', 'end.'])
  else if pName = 'FcFrame.dfm' then
    Result:= TT3s4.Lines(['object FcFrame: TFcFrame', '  object BtnF: TButton', '    Caption = ''F''', '  end', '  object BtnL: TButton', '    Caption = ''L''', '  end', 'end'])
  else if pName = 'FcHost.pas' then
    Result:= TT3s4.Lines(['unit FcHost;', '', 'interface', '', 'uses', '  System.Classes, Vcl.Forms, FcFrame;', '', 'type', '  TFcHost = class(TForm)', '    Frm1: TFcFrame;', '  end;', '', 'implementation', '', '{$R *.dfm}', '', 'end.'])
  else if pName = 'FcHost.dfm' then
    Result:= TT3s4.Lines(['object FcHost: TFcHost', '  inline Frm1: TFcFrame', '    inherited BtnF: TButton', '      Caption = ''Hosted''', '    end', '  end', 'end'])
  else if pName = 'FcList.pas' then
    Result:= TT3s4.Lines(['unit FcList;', '', 'interface', '', 'uses', '  System.Classes, Vcl.Forms, Vcl.StdCtrls;', '', 'type', '  TFcList = class(TForm)', '    BtnI: TButton;', '  end;', '', 'implementation', '', 'end.'])
  else if pName = 'FcList.dfm' then
    Result:= TT3s4.Lines(['object FcList: TFcList', '  Things = (', '    BtnI', '    Other)', '  object BtnI: TButton', '  end', 'end'])
  else
    Result:= '';
end;

const
  FILES: array[0..13] of string = ('FcMod.pas', 'FcMod.dfm', 'FcMain.pas', 'FcMain.dfm', 'FcKid.pas', 'FcKid.dfm', 'FcOther.pas', 'FcOther.dfm', 'FcFrame.pas', 'FcFrame.dfm',
    'FcHost.pas', 'FcHost.dfm', 'FcList.pas', 'FcList.dfm');

/// <summary>The runner's Reset-Fx.</summary>
procedure ResetFx(const pFc: TFc);
begin
  for var N: string in FILES do
    TT3s4.PutAscii(pFc.Src + '\' + N, FileText(N));
end;

/// <summary>The runner's Index-Fx: a rebuild of the folder index with no library.</summary>
procedure IndexFx(const pFc: TFc);
begin
  TT3s4.Eng(pFc.Fx, ['index', pFc.Src, '--db', pFc.Db, '--library-db', 'none', '--rebuild']);
end;

function PlanSymbol(const pFc: TFc; const pQ, pTo: string): TRnPlan;
begin
  Result:= TT3s4.Plan(pFc.Fx, pFc.Db, pQ, pTo, 'none');
end;

function ApplySymbol(const pFc: TFc; const pQ, pTo: string): TDLProcResult;
begin
  Result:= TT3s4.Eng(pFc.Fx, ['rename', '--kind', 'symbol', '--name', pQ, '--to', pTo, '--db', pFc.Db, '--library-db', 'none', '--apply', '--no-backup']);
end;

function TextOf(const pFc: TFc; const pName: string): string;
begin
  Result:= TT3s4.Txt(pFc.Src + '\' + pName);
end;

const
  RSVARS_BAT = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@c738 -- REVIEWED 2026-12-23 PS25-11: the installed Delphi rsvars.bat as in the runner (the load proof needs RAD Studio; it SKIPs without)
  BUILD_MS = 600000;
  RUN_MS = 60000;
  TAIL_CHARS = 600;
  LOAD_UNITS: array[0..3] of string = ('FcMod', 'FcMain', 'FcKid', 'FcOther');
  ID_F5_BUILDS = 'f5 builds';
  ID_F5_LOADS = 'f5 every form loads; each FocusControl and the cross-form menu bound';
  ID_PC1_COMPILES = 'pc1 a field renamed without its form compiles';
  ID_PC1_NIL = 'pc1 and the field is nil at run time';

/// <summary>The runner's Load-Proof: compiles FcLoad.dpr against the fixture units with dcc64 (under the DLTester dcc gate) and runs it.</summary>
/// <param name="pFc">The lab.</param>
/// <param name="pTag">Folder tag (after / partial).</param>
/// <param name="pBuilt">True when the build exited 0.</param>
/// <param name="pExit">Exit code of the program (-1 when it did not build).</param>
/// <returns>The program output, or the tail of the build log when it did not build.</returns>
function LoadProof(const pFc: TFc; const pTag: string; out pBuilt: Boolean; out pExit: Integer): string;
begin
  var Dir: string:= pFc.Fx.P('load-' + pTag);
  TDirectory.CreateDirectory(Dir);
  for var K: string in LOAD_UNITS do
  begin
    TFile.Copy(pFc.Src + '\' + K + '.pas', Dir + '\' + K + '.pas', True);
    TFile.Copy(pFc.Src + '\' + K + '.dfm', Dir + '\' + K + '.dfm', True);
  end;
  TT3s4.PutAscii(Dir + '\FcLoad.dpr', TT3s4.Lines(['program FcLoad;', '{$APPTYPE CONSOLE}', 'uses', '  System.SysUtils, Vcl.Forms, FcMod, FcMain, FcKid, FcOther;', 'begin',
    '  var M:= TFcMod.Create(Application);', '  var F:= TFcForm.Create(Application);', '  var K:= TFcKid.Create(Application);', '  var O:= TFcOther.Create(Application);',
    '  Writeln(F.Lbl.FocusControl.Name, '' '', K.Lbl.FocusControl.Name, '' '', O.Lbl2.FocusControl.Name);', '  Writeln(F.PopupMenu.Name, '' '', M.ComponentCount, '' '', F.Weight);',
    '  var Field:= F.FieldAddress(''BtnRun'');', '  Writeln(if Field = nil then ''no-field'' else if PPointer(Field)^ = nil then ''field-nil'' else ''field-bound'');', 'end.']));
  var Bat: string:= Dir + '.bat';
  TFile.WriteAllText(Bat, '@echo off'#13#10'call "' + RSVARS_BAT + '"'#13#10'cd /D "' + Dir + '"'#13#10'dcc64 -B -Q "-NSSystem;Winapi;Vcl;Vcl.Imaging;Data" FcLoad.dpr'#13#10'exit /b %ERRORLEVEL%'#13#10, TEncoding.ASCII);
  var Slot: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@071e -- REVIEWED 2026-12-23 PS25-11: the reference IS the dcc gate slot; holding it and then setting it to nil releases the gate before the run
  var B: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', Bat], Dir, BUILD_MS);
  pBuilt:= B.ExitCode = 0;
  pExit:= -1;
  if not pBuilt then
  begin
    Exit(Copy(B.Both, Max(1, Length(B.Both) - TAIL_CHARS), TAIL_CHARS));
  end;
  Slot:= nil;
  var R: TDLProcResult:= TDLProcess.Run(Dir + '\FcLoad.exe', [], Dir, RUN_MS);
  pExit:= R.ExitCode;
  Result:= R.Both;
end;

/// <summary>The runner's load-proof block: f5 on the renamed fixture, then pc1 (a field renamed without its form).</summary>
/// <param name="pRec">Recorder.</param>
/// <param name="pFc">The lab (the fixture after f1, f2 and f4).</param>
procedure LoadProofChecks(pRec: TC4Rec; const pFc: TFc);
begin
  if not TFile.Exists(RSVARS_BAT) then
  begin
    for var Id: string in [ID_F5_BUILDS, ID_F5_LOADS, ID_PC1_COMPILES, ID_PC1_NIL] do
    begin
      pRec.Add(Id, True, 'SKIP: no rsvars.bat, no load proof');
    end;
    Exit;
  end;
  var Built: Boolean;
  var Code: Integer;
  var Out: string:= LoadProof(pFc, 'after', Built, Code);
  pRec.Add(ID_F5_BUILDS, Built, Out);
  pRec.Add(ID_F5_LOADS, (Code = 0) and C4Rx(Out, 'BtnRun BtnRun BtnGo') and C4Rx(Out, 'PopX 1 3') and C4Rx(Out, 'field-bound'), Out);
  ResetFx(pFc);
  TT3s4.PutAscii(pFc.Src + '\FcMain.pas', TextOf(pFc, 'FcMain.pas').Replace('BtnGo: TButton', 'BtnRun: TButton'));
  Out:= LoadProof(pFc, 'partial', Built, Code);
  pRec.Add(ID_PC1_COMPILES, Built, Out);
  pRec.Add(ID_PC1_NIL, C4Rx(Out, 'field-nil'), Out);
end;

procedure TDLT3s4RenameFormComponentTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s4formcomp');
  SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', '1');
  try
    var Fc: TFc;
    Fc.Fx:= Fx;
    Fc.Src:= Fx.P('src');
    Fc.Db:= Fx.P('fx.sqlite');
    TDirectory.CreateDirectory(Fc.Src);
    ResetFx(Fc);
    IndexFx(Fc);
    var P: TRnPlan:= PlanSymbol(Fc, 'FcMain.TFcForm.BtnGo', 'BtnRun');
    FRec.Add('f1 0 undecided', P.Decided, P.Raw);
    FRec.Add('f1 3 form edits: object, Prop = Name, inherited', P.EditsIn('.dfm') = 3, P.Raw);  // dl:ok magic-literal@a27e -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var A: TDLProcResult:= ApplySymbol(Fc, 'FcMain.TFcForm.BtnGo', 'BtnRun');
    FRec.Add('f2 applies, exit 0', A.ExitCode = 0, A.Both);
    var M: string:= TextOf(Fc, 'FcMain.dfm');
    FRec.Add('f2 object header', C4Rx(M, 'object BtnRun: TButton'), M);
    FRec.Add('f2 property value', C4Rx(M, 'FocusControl = BtnRun'), M);
    FRec.Add('f2 a string stays', C4Rx(M, 'Caption = ''BtnGo stays'''), M);
    FRec.Add('f2 descendant inherited header', C4Rx(TextOf(Fc, 'FcKid.dfm'), 'inherited BtnRun: TButton'), TextOf(Fc, 'FcKid.dfm'));
    FRec.Add('f2 the field', C4Rx(TextOf(Fc, 'FcMain.pas'), 'BtnRun: TButton;'), TextOf(Fc, 'FcMain.pas'));
    FRec.Add('f3 the unrelated form is byte-identical', TextOf(Fc, 'FcOther.dfm') = FileText('FcOther.dfm'));
    FRec.Add('f3 the unrelated unit is byte-identical', TextOf(Fc, 'FcOther.pas') = FileText('FcOther.pas'));

    IndexFx(Fc);
    P:= PlanSymbol(Fc, 'FcMod.TFcMod.Pop', 'PopX');
    FRec.Add('f4 0 undecided, 2 form edits', P.Decided and (P.EditsIn('.dfm') = 2), P.Raw);
    A:= ApplySymbol(Fc, 'FcMod.TFcMod.Pop', 'PopX');
    FRec.Add('f4 applies, Prop = Owner.Name followed', (A.ExitCode = 0) and C4Rx(TextOf(Fc, 'FcMain.dfm'), 'PopupMenu = FcModule\.PopX'), A.Both);

    LoadProofChecks(FRec, Fc);
    ResetFx(Fc);
    IndexFx(Fc);
    P:= PlanSymbol(Fc, 'FcFrame.TFcFrame.BtnF', 'BtnZ');
    FRec.Add('n1 a frame''s component overridden under an inline: [dfm-name-unbound]', P.HasKind('dfm-name-unbound'), P.Raw);
    P:= PlanSymbol(Fc, 'FcFrame.TFcFrame.BtnL', 'BtnM');
    FRec.Add('n1b its sibling, not overridden there, is proved', P.Decided and (P.EditsIn('.dfm') = 1), P.Raw);
    P:= PlanSymbol(Fc, 'FcMain.TFcForm.Weight', 'Heft');
    FRec.Add('n2 a published property stays refused: [dfm-name-unbound]', P.HasKind('dfm-name-unbound'), P.Raw);
    P:= PlanSymbol(Fc, 'FcList.TFcList.BtnI', 'BtnJ');
    var OnLine3: Integer:= 0;
    for var I: Integer:= 0 to High(P.EditFiles) do
      if P.EditFiles[I].EndsWith('FcList.dfm', True) and (P.EditLines[I] = 3) then  // dl:ok magic-literal@66c2 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
        Inc(OnLine3);
    FRec.Add('n3 a plain list value is a form edit, not refused', P.Decided and (OnLine3 = 1), P.Raw);
    TT3s4.PutAscii(Fc.Src + '\Stray.dfm', TT3s4.Lines(['object Stray: TNobodyKnows', '  object BtnGo: TButton', '  end', 'end']));
    IndexFx(Fc);
    P:= PlanSymbol(Fc, 'FcMain.TFcForm.BtnGo', 'BtnRun');
    var StrayIn: string:= TT3s4.OneCell(Fx, Fc.Db, 'select count(*) as n from files where path like ''%Stray.dfm''', 'n');
    FRec.Add('n4 a form whose root class is not indexed: [dfm-name-unbound]', (StrayIn = '0') or P.HasKind('dfm-name-unbound'), 'stray=' + StrayIn + ' ' + P.Raw);
  finally
    SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', nil);
    Fx.Free;
  end;
end;

procedure TDLT3s4RenameFormComponentTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s4RenameFormComponentTest.T1RenameFormComponentCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenameFormComponentCheck', ['f1 0 undecided', 'f1 3 form edits: object, Prop = Name, inherited', 'f2 applies, exit 0', 'f2 object header', 'f2 property value',
    'f2 a string stays', 'f2 descendant inherited header', 'f2 the field', 'f3 the unrelated form is byte-identical', 'f3 the unrelated unit is byte-identical',
    'f4 0 undecided, 2 form edits', 'f4 applies, Prop = Owner.Name followed', ID_F5_BUILDS, ID_F5_LOADS, ID_PC1_COMPILES, ID_PC1_NIL, 'n1 a frame''s component overridden under an inline: [dfm-name-unbound]',
    'n1b its sibling, not overridden there, is proved', 'n2 a published property stays refused: [dfm-name-unbound]', 'n3 a plain list value is a form edit, not refused',
    'n4 a form whose root class is not indexed: [dfm-name-unbound]']);
  TDUnitX.RegisterTestFixture(TDLT3s4RenameFormComponentTest);

end.
