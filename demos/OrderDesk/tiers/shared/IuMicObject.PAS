unit IuMicObject;

{ Written once by drag-lint (repo gen-orm / gen-dataservice --base-units on) and kept when it exists: change it freely.
  The interfaces the generated objects and data services implement. }

interface

uses
  System.Classes,
  uMicStreamTypes;

type
  /// <summary>One row of a table: what every generated interface Imc&lt;TABLE&gt; has beside its columns.</summary>
  IMicObject = interface
    ['{0E4C6D52-93B1-4C0B-8E8E-6B0E5D3A7F21}']
    /// <summary>Reads Modified.</summary>
    /// <returns>True when a column was set since the last load, save or Initialize.</returns>
    function GetModified: Boolean;
    /// <summary>Sets Modified.</summary>
    /// <param name="pValue">The new state.</param>
    procedure SetModified(const pValue: Boolean);
    /// <summary>Puts every column back to its default value.</summary>
    procedure Initialize;
    /// <summary>Writes the object at the position of the stream: the length of the body (4 bytes), then the body.</summary>
    /// <param name="pStream">The stream; it is not closed.</param>
    /// <returns>Ok, or why the object was not written.</returns>
    function WriteTo(pStream: TStream): TMicStreamResult;
    /// <summary>Reads an object WriteTo wrote.</summary>
    /// <param name="pStream">The stream, at the start of the object.</param>
    /// <returns>Ok, or why the object was not read; the columns then have their default values, never half a row.</returns>
    function ReadFrom(pStream: TStream): TMicStreamResult;
    /// <summary>True when a column was set since the last load, save or Initialize.</summary>
    property Modified: Boolean read GetModified write SetModified;
  end;

  /// <summary>Any data service; a generated service implements the typed interface below.</summary>
  IDataService = interface
    ['{5B0F7E0A-6C1D-4E8B-A1C7-2F9D4B6E8C13}']
  end;

  /// <summary>Loads and saves the rows of one table.</summary>
  IDataService<I: IMicObject> = interface(IDataService)
    /// <summary>Loads the row whose key columns pObj has.</summary>
    /// <param name="pObj">The object to fill.</param>
    /// <returns>True when the row exists.</returns>
    function Load(const pObj: I): Boolean;
    /// <summary>Inserts or updates the row of pObj.</summary>
    /// <param name="pObj">The object to save.</param>
    /// <returns>True when the row was written.</returns>
    function Save(const pObj: I): Boolean;
    /// <summary>The next value of the generator of the table.</summary>
    /// <returns>The value; 0 when the table has none.</returns>
    function NextID: Int64;
  end;

implementation

end.
