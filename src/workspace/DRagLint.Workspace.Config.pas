unit DRagLint.Workspace.Config;

interface

uses
  System.Classes
  , System.IOUtils
  , System.Generics.Collections
  ; { v0.42: lets TJSONArray.GetValue inline (was H2443) }

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Workspace.Config.pas) ?, DRagLint.CLI.Workspace.DoWorkspace (DRagLint.CLI.Workspace.pas), DRagLint.CLI.Workspace.WorkspaceEntryDb (DRagLint.CLI.Workspace.pas) ?, DRagLint.CLI.Workspace.WorkspaceEntryFileCount (DRagLint.CLI.Workspace.pas) ?, DRagLint.Workspace.Config.TWorkspaceConfigIO.LoadFromFile (DRagLint.Workspace.Config.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.CLI.Workspace, DRagLint.Workspace.Config</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TWorkspaceProject = record
    Path   : string ;
    ScanDir: Boolean;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Workspace.Config.pas), [drag-lint]DRagLint.CLI.Workspace.DoWorkspace (DRagLint.CLI.Workspace.pas) ?, [dclDragLintWizard]DragLint.Plugin.ProjectNotifier.TDragLintProjectNotifier.SpawnIndexer (DragLint.Plugin.ProjectNotifier.pas), [dclDragLintWizard,drag-lint]DRagLint.Workspace.Config.TWorkspaceConfigIO.LoadFromFile (DRagLint.Workspace.Config.pas), [dclDragLintWizard,drag-lint]DRagLint.Workspace.Config.TWorkspaceConfigIO.SaveToFile (DRagLint.Workspace.Config.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.Workspace, [dclDragLintWizard]DragLint.Plugin.ProjectNotifier, [dclDragLintWizard,drag-lint]DRagLint.Workspace.Config</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TWorkspaceConfig = record
    Name    : string                   ;
    Projects: TArray<TWorkspaceProject>;
    SharedDb: string                   ; // relative to config file dir
    RootDir : string                   ; // populated after Load -- absolute dir containing config
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.Workspace.DoWorkspace (DRagLint.CLI.Workspace.pas), [dclDragLintWizard]DragLint.Plugin.ProjectNotifier.TDragLintProjectNotifier.SpawnIndexer (DragLint.Plugin.ProjectNotifier.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.Workspace, [dclDragLintWizard]DragLint.Plugin.ProjectNotifier</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TWorkspaceConfigIO = class
    public
      /// <summary><!-- drag-lint:auto sum -->TWorkspaceConfigIO</summary>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TWorkspaceConfig -- Observed:
      /// Default(TWorkspaceConfig).</returns>
      /// <exception cref="EJSONException"><!-- drag-lint:auto exc -->Invalid JSON in workspace config: %s</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: [drag-lint]DRagLint.CLI.Workspace.DoWorkspace (DRagLint.CLI.Workspace.pas), [dclDragLintWizard]DragLint.Plugin.ProjectNotifier.TDragLintProjectNotifier.SpawnIndexer (DragLint.Plugin.ProjectNotifier.pas)</para>
      /// <para>Calls: Default, DRagLint.Core.Encoding.TSourceFile.ReadUserText, System.JSON.TJSONAncestor.Value, System.JSON.TJSONArray.GetCount, System.JSON.TJSONArray.GetValue, System.JSON.TJSONObject.GetValue, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.Exception.CreateFmt, TJSONArray, TJSONObject</para>
      /// <para>Complexity: 11 (cyclomatic, outer body), 47 lines (full implementation)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadUserText"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Value"/>
      /// <seealso cref="System.JSON.TJSONArray.GetCount"/>
      /// <seealso cref="System.JSON.TJSONArray.GetValue"/>
      /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function LoadFromFile(const APath: string): TWorkspaceConfig; static;
      /// <param name="AConfig"><!-- drag-lint:auto type -->const TWorkspaceConfig</param>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.Workspace.DoWorkspace (DRagLint.CLI.Workspace.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadUserText, DRagLint.Core.JsonFile.WriteFileAtomic, DRagLint.Workspace.Config.EntryOf, DRagLint.Workspace.Config.SetMember, System.JSON.TJSONAncestor.Format/1, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONObject.Create/0, System.JSON.TJSONObject.GetValue, System.JSON.TJSONString.Create/1 (+6 more)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadUserText"/>
      /// <seealso cref="DRagLint.Core.JsonFile.WriteFileAtomic"/>
      /// <seealso cref="DRagLint.Workspace.Config.EntryOf"/>
      /// <seealso cref="DRagLint.Workspace.Config.SetMember"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Format"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      /// <summary>Writes name, shared_db and projects; whatever else an existing file holds stays in it.</summary>
      /// <exception cref="EJSONException">The existing file holds no JSON object; it is left alone.</exception>
      class procedure SaveToFile(const AConfig: TWorkspaceConfig; const APath: string); static;
      /// <param name="AStartDir"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: ''; Dir.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: [drag-lint]DRagLint.CLI.Workspace.DoWorkspace (DRagLint.CLI.Workspace.pas), [dclDragLintWizard]DragLint.Plugin.ProjectNotifier.TDragLintProjectNotifier.SpawnIndexer (DragLint.Plugin.ProjectNotifier.pas)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Workspace.Config.TWorkspaceConfigIO.LoadFromFile"/>
      /// <seealso cref="DRagLint.Workspace.Config.TWorkspaceConfigIO.SaveToFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function FindWorkspaceRoot(const AStartDir: string): string; static;
  end;

const
  WORKSPACE_FILENAME = '.drag-lint-workspace.json';
  DEFAULT_SHARED_DB  = '.drag-lint-workspace.sqlite';

implementation

uses
  System.JSON,
  System.SysUtils,
  DRagLint.Core.Encoding,
  DRagLint.Core.JsonFile;

{ TWorkspaceConfigIO }

class function TWorkspaceConfigIO.LoadFromFile( const APath: string): TWorkspaceConfig;
var
  Content: string           ;
  Root   : TJSONObject      ;
  ProjArr: TJSONArray       ;
  ProjObj: TJSONObject      ;
  I      : Integer          ;
  V      : TJSONValue       ;
  B      : TJSONBool        ;
  P      : TWorkspaceProject;
begin
  Result:= Default(TWorkspaceConfig);
  Result.SharedDb:= DEFAULT_SHARED_DB;
  Result.RootDir:= TPath.GetDirectoryName(TPath.GetFullPath(APath));

  Content:= TSourceFile.ReadUserText(APath);
  Root:= TJSONObject.ParseJSONValue(Content) as TJSONObject;
  if Root = nil then raise EJSONException.CreateFmt('Invalid JSON in workspace config: %s', [APath]);
  try
    V:= Root.GetValue('name');
    if (V <> nil) and (V.Value <> '') then Result.Name:= V.Value;

    V:= Root.GetValue('shared_db');
    if (V <> nil) and (V.Value <> '') then Result.SharedDb:= V.Value;

    V:= Root.GetValue('projects');
    if V is TJSONArray then
    begin
      ProjArr:= TJSONArray(V);
      SetLength(Result.Projects, ProjArr.Count);
      for I:= 0 to ProjArr.Count - 1 do
      begin
        P:= Default(TWorkspaceProject);
        if ProjArr[I] is TJSONObject then
        begin
          ProjObj:= TJSONObject(ProjArr[I]);
          var PathV:= ProjObj.GetValue('path');
          if PathV <> nil then P.Path:= PathV.Value;
          B:= ProjObj.GetValue('scan_dir') as TJSONBool;
          if B <> nil then P.ScanDir:= B.AsBoolean;
        end;
        Result.Projects[I]:= P;
      end;
    end; // if
  finally
    Root.Free;
  end; // try
end; // function

{ Gives the member a value in its place, or adds it at the end. }
procedure SetMember(const pInto: TJSONObject; const pName: string; const pValue: TJSONValue);
begin
  var Pair: TJSONPair:= pInto.Get(pName);
  if Pair = nil then pInto.AddPair(pName, pValue) else Pair.JsonValue:= pValue;
end;

{ The entry of the file for this project, as a copy with everything it holds; a new object when the file has none. The caller owns it. }
function EntryOf(const pOld: TJSONValue; const pProject: TWorkspaceProject): TJSONObject;
begin
  Result:= nil;
  if pOld is TJSONArray then
    for var Item: TJSONValue in TJSONArray(pOld) do
      if (Result = nil) and (Item is TJSONObject) and (TJSONObject(Item).GetValue<string>('path', '') = pProject.Path) then
        Result:= TJSONObject(Item.Clone);
  if Result = nil then Result:= TJSONObject.Create;
  SetMember(Result, 'path', TJSONString.Create(pProject.Path));
  if pProject.ScanDir or (Result.Get('scan_dir') <> nil) then SetMember(Result, 'scan_dir', TJSONBool.Create(pProject.ScanDir));
end;

class procedure TWorkspaceConfigIO.SaveToFile(const AConfig: TWorkspaceConfig; const APath: string);
var
  JsonText: string;
begin
  var Root: TJSONValue:= if TFile.Exists(APath) then TJSONObject.ParseJSONValue(TSourceFile.ReadUserText(APath)) else TJSONObject.Create;
  try
    if Root is not TJSONObject then raise EJSONException.CreateFmt('Invalid JSON in workspace config: %s', [APath]);
    var Projects: TJSONArray:= TJSONArray.Create;
    for var P: TWorkspaceProject in AConfig.Projects do
      Projects.AddElement(EntryOf(TJSONObject(Root).GetValue('projects'), P));
    SetMember(TJSONObject(Root), 'name', TJSONString.Create(AConfig.Name));
    SetMember(TJSONObject(Root), 'shared_db', TJSONString.Create(AConfig.SharedDb));
    SetMember(TJSONObject(Root), 'projects', Projects);
    JsonText:= Root.Format(2);
  finally
    Root.Free;
  end; // try
  WriteFileAtomic(APath, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(JsonText));
end; // procedure

class function TWorkspaceConfigIO.FindWorkspaceRoot( const AStartDir: string): string;
var
  Dir      : string;
  Parent   : string;
  Candidate: string;
begin
  Result:= '';
  Dir:= TPath.GetFullPath(AStartDir);
  while Dir <> '' do
  begin
    Candidate:= TPath.Combine(Dir, WORKSPACE_FILENAME);
    if TFile.Exists(Candidate) then
    begin
      Result:= Dir;
      Exit;
    end;
    Parent:= TPath.GetDirectoryName(Dir);
    // Stop at drive root (Parent = Dir means we're at root)
    if (Parent = '') or (Parent = Dir) then Break;
    Dir:= Parent;
  end;
end; // function

end.
