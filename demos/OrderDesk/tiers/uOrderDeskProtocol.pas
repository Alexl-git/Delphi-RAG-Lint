unit uOrderDeskProtocol;

{ What client and server agree on beside the row classes: address, actions and status codes.
  A request is POST /<TABLE>/<action> with one row, written by WriteTo, as its body. }

interface

const
  /// <summary>The server listens on this computer only: it asks nobody for a password.</summary>
  SERVER_ADDRESS = '127.0.0.1';
  /// <summary>The port of the server.</summary>
  SERVER_PORT = 8087;
  /// <summary>Reads the row whose key columns the request has.</summary>
  ACTION_LOAD = 'load';
  /// <summary>Inserts the row or updates the one with the same key.</summary>
  ACTION_SAVE = 'save';
  /// <summary>A row in the stream form of the generated classes.</summary>
  MIME_ROW = 'application/octet-stream';
  /// <summary>Done; the body of the answer is the row.</summary>
  HTTP_OK = 200;
  /// <summary>Not a request this server knows, or a damaged row; the body says why.</summary>
  HTTP_BAD_REQUEST = 400;
  /// <summary>No row has this key.</summary>
  HTTP_NOT_FOUND = 404;
  /// <summary>The database refused; the body says why.</summary>
  HTTP_FAILED = 500;

implementation

end.
