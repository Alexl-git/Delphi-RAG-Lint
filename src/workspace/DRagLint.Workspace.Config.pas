unit DRagLint.Workspace.Config;

interface

uses
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.JSON
  , System.Generics.Collections
  ; { v0.42: lets TJSONArray.GetValue inline (was H2443) }

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Workspace.Config.pas) ?, DRagLint.CLI.Workspace.DoWorkspace (DRagLint.CLI.Workspace.pas), DRagLint.Workspace.Config.TWorkspaceConfigIO.LoadFromFile (DRagLint.Workspace.Config.pas), DRagLint.Workspace.Config.TWorkspaceConfigIO.SaveToFile (DRagLint.Workspace.Config.pas) ?</para>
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
      /// <para>Calls: Default, System.JSON.TJSONAncestor.Value, System.JSON.TJSONArray.GetCount, System.JSON.TJSONArray.GetValue, System.JSON.TJSONObject.GetValue, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.Exception.CreateFmt, System.SysUtils.TEncoding.GetUTF8, TJSONArray, TJSONObject</para>
      /// <para>Complexity: 11 (cyclomatic, outer body), 47 lines (full implementation)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="System.JSON.TJSONAncestor.Value"/>
      /// <seealso cref="System.JSON.TJSONArray.GetCount"/>
      /// <seealso cref="System.JSON.TJSONArray.GetValue"/>
      /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
      /// <seealso cref="System.JSON.TJSONValue.ParseJSONValue"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function LoadFromFile(const APath: string): TWorkspaceConfig; static;
      /// <param name="AConfig"><!-- drag-lint:auto type -->const TWorkspaceConfig</param>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.Workspace.DoWorkspace (DRagLint.CLI.Workspace.pas)</para>
      /// <para>Calls: System.JSON.TJSONAncestor.Format/1, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONBool.Create, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.SysUtils.TEncoding.GetUTF8</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="System.JSON.TJSONAncestor.Format"/>
      /// <seealso cref="System.JSON.TJSONArray.AddElement"/>
      /// <seealso cref="System.JSON.TJSONArray.Create"/>
      /// <seealso cref="System.JSON.TJSONBool.Create"/>
      /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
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
        if ProjArr.Items[I] is TJSONObject then
        begin
          ProjObj:= TJSONObject(ProjArr.Items[I]);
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

class procedure TWorkspaceConfigIO.SaveToFile(const AConfig: TWorkspaceConfig; const APath: string);
var
  Root    : TJSONObject      ;
  ProjArr : TJSONArray       ;
  ProjObj : TJSONObject      ;
  P       : TWorkspaceProject;
  JsonText: string           ;
begin
  Root:= TJSONObject.Create;
  try
    Root.AddPair('name'     , AConfig.Name    );
    Root.AddPair('shared_db', AConfig.SharedDb);
    ProjArr:= TJSONArray.Create;
    Root.AddPair('projects', ProjArr);
    for P in AConfig.Projects do
    begin
      ProjObj:= TJSONObject.Create;
      ProjObj.AddPair('path', P.Path);
      if P.ScanDir then ProjObj.AddPair('scan_dir', TJSONBool.Create(True));
      ProjArr.AddElement(ProjObj);
    end;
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
