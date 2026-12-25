unit DragLint.Plugin.GhostDfmOta;

/// <summary>GHOST-1 IDE side: wraps one open IOTAFormEditor as an IGhostFormSource for the pure
/// overlay builder in DragLint.Plugin.GhostDfm. The only ToolsAPI code of the feature.</summary>
/// <remarks>Modified flag: IOTAEditor.Modified, which IOTAFormEditor inherits (ToolsAPI.pas, IOTAEditor
/// "Returns the editor specific modified status") -- unlike IOTAModule.Modified it is on the interface
/// in RAD 37. Main thread only. Every method may raise; TGhostOverlayManifest.AddForm catches.</remarks>

interface

uses
  System.SysUtils,
  ToolsAPI,
  DragLint.Plugin.GhostDfm;

type
  /// <summary>One open form editor seen through IGhostFormSource.</summary>
  TOtaGhostFormSource = class(TInterfacedObject, IGhostFormSource)
  strict private
    FForm: IOTAFormEditor;
    FPasPath: string;
  public
    /// <summary>Wraps a form editor.</summary>
    /// <param name="pForm">The module's form editor; must not be nil.</param>
    /// <param name="pPasPath">Full path of the module's .pas.</param>
    constructor Create(const pForm: IOTAFormEditor; const pPasPath: string);
    /// <summary>The form editor's file name (the .dfm).</summary>
    /// <returns>The path.</returns>
    function DfmPath: string;
    /// <summary>The owning unit given to the constructor.</summary>
    /// <returns>The path.</returns>
    function PasPath: string;
    /// <summary>IOTAEditor.Modified of the form editor.</summary>
    /// <returns>True when the designer has unsaved changes.</returns>
    function IsModified: Boolean;
    /// <summary>Streams the designer form (GetFormResource) and converts it to text .dfm.</summary>
    /// <returns>The text; '' when the stream is empty or does not convert.</returns>
    function DfmText: string;
    /// <summary>The owning unit's bytes on disk.</summary>
    /// <returns>The bytes.</returns>
    function PasBytes: TBytes;
  end;

implementation

uses
  DRagLint.Core.Encoding,
  System.Classes,
  System.IOUtils,
  Winapi.ActiveX;

constructor TOtaGhostFormSource.Create(const pForm: IOTAFormEditor; const pPasPath: string);
begin
  inherited Create;
  FForm:= pForm;
  FPasPath:= pPasPath;
end;

function TOtaGhostFormSource.DfmPath: string;
begin
  Result:= FForm.FileName;
end;

function TOtaGhostFormSource.PasPath: string;
begin
  Result:= FPasPath;
end;

function TOtaGhostFormSource.IsModified: Boolean;
begin
  Result:= FForm.Modified;
end;

function TOtaGhostFormSource.DfmText: string;
var
  Bin: TMemoryStream;
  Adapter: IStream;
  B: TBytes;
begin
  Result:= '';
  Bin:= TMemoryStream.Create;
  try
    Adapter:= TStreamAdapter.Create(Bin, soReference);
    FForm.GetFormResource(Adapter);
    Adapter:= nil;
    if Bin.Size = 0 then Exit;
    SetLength(B, Bin.Size);
    Bin.Position:= 0;
    Bin.ReadBuffer(B[0], Bin.Size);
    Result:= BinaryDfmToText(B);
  finally
    Bin.Free;
  end;
end;

function TOtaGhostFormSource.PasBytes: TBytes;
begin
  Result:= TSourceFile.ReadAllBytes(FPasPath);
end;

end.
