namespace eval qc {
    namespace export http_*
}

proc qc::http_curl {args} {
    #| This is a wrapper for TclCurl
    # If run within AOLserver uses ns_proxy to make thread safe.
    set script {
	proc main {args} {
	    package require TclCurl
	    set curlHandle [curl::init]
            if { [set index [lsearch $args -infovar]]!=-1 } {
                set infovar [lindex $args [expr {$index+1}]]
                set args [lreplace $args $index [expr {$index+1}]]
            }
	    $curlHandle configure {*}$args
	    catch { $curlHandle perform } curlErrorNumber
	    set responsecode [$curlHandle getinfo responsecode]
            if { [info exists infovar] } {
                foreach property {effectiveurl httpcode responsecode filetime totaltime namelookuptime connecttime pretransfertime starttransfertime sizeupload sizedownload speeddownload speedupload headersize requestsize sslverifyresult contentlengthdownload contentlengthupload contenttype} { 
                    dict set $infovar $property [$curlHandle getinfo $property] 
                }
            }
	    $curlHandle cleanup
	    set dict {}
	    foreach var [info locals] {
		switch -- $var {
		    args -
		    dict -
                    infovar -
                    index -
                    property -
		    curlHandle {}
		    default {
			if { [array exists $var] } {
			    lappend dict $var [array get $var]
			} else {
			    lappend dict $var [set $var]
			}
		    }
		}
	    }
	    return $dict
	}
    }
    append script [list main {*}$args]

    if { [info commands ns_proxy] eq "ns_proxy" } {
        # We are running under AOLserver so wrap with ns_proxy

        set handle [ns_proxy get myproxy]

        if { [dict exists $args -timeout] } {
	    # The proxy may timeout first due to a dns lookup so double timeout
	    set timeout [expr {[dict get $args -timeout]*1000*2}]
        } else {
	    # default timeout 60seconds
	    set timeout 60000
        }
        ::try {
	    set dict [ns_proxy eval $handle $script $timeout]
	    ns_proxy release $handle
	    return $dict
        } on error {error_message options} {
	    ns_proxy release $handle
	    error $error_message [dict get $options -errorinfo] [dict get $options -errorcode]
        }
    } else {
        # no ns_proxy so evaluate directly
        return [eval $script]
    }
}

proc qc::http_get {args} {
    # usage http_get ?-timeout timeout? ?-headers {name value name value ...}? ?-noproxy? url
    args \
        $args \
        -timeout 60 \
        -sslversion tlsv1 \
        -headers {} \
        -valid_response_codes {200} \
        -noproxy \
        -response_headers false \
        -response_code false \
        -- \
        url

    set httpheaders {}
    foreach {name value} $headers {
	lappend httpheaders [qc::http_header $name $value]
    }
    dict2vars [qc::http_curl {*}[qc::iif [info exists noproxy] {-proxy ""} {}] -headervar return_headers -url $url -sslverifypeer 0 -sslverifyhost 0 -timeout $timeout -sslversion $sslversion -followlocation 1 -httpheader $httpheaders  -bodyvar html] return_headers html responsecode curlErrorNumber

    switch $curlErrorNumber {
	0 {
            if { [in $valid_response_codes $responsecode] } {
                # OK
                set response_body [encoding convertfrom [qc::http_encoding $return_headers $html] $html]
                if { !$response_headers && !$response_code } {
                    # Only return the response body.
                    return $response_body
                } else {
                    # User has requested response headers and/or code alongside the response body.
                    set response [dict create \
                                      body $response_body \
                                     ]

                    if { $response_code } {
                        dict set response code $responsecode
                    }

                    if { $response_headers } {
                        dict set response headers $return_headers
                    }

                    return $response
                }
            } else {
                switch $responsecode {                    
                    404 {return -code error -errorcode CURL "URL NOT FOUND $url"}
                    500 {return -code error -errorcode CURL "SERVER ERROR $url"}
                    default {return -code error -errorcode CURL "RESPONSE $responsecode while contacting $url"}
                }
            }
	}
	28 {
	    return -code error -errorcode TIMEOUT "Timeout after $timeout seconds trying to contact $url"
	}
	default {
	    return -code error -errorcode CURL [curl::easystrerror $curlErrorNumber]
	}
    }
}

proc qc::http_encoding {headers body} {
    #| Return the TCL encoding scheme used for http.
    # Try to determine the http encoding from the following sources (in this order):
    #   * HTTP-Header (charset attribute)
    #   * XML declaration (encoding attribute)
    # Otherwise return iso8859-1 as the default http encoding.
    # TODO this defaults to iso8859-1 for non-xml, but xml_encoding defaults to utf-8
    # I suspect this should be updated to default to utf-8 also.
    set encoding [qc::http_header_encoding $headers]
    if { $encoding eq "" } {
	if { [regexp {^\s*<\?xml} $body] } {
	    # Its an XML document
	    set encoding [qc::xml_encoding $body]
	} else {
	    set encoding "iso8859-1"
	}
    }
    return $encoding
}

proc qc::http_head {args} {
    #| Return a dict of name value pairs returned by the server in the HTTP header
    # usage http_head ?-timeout timeout? ?-useragent useragent? url
    args $args -headers {} -timeout 60 -useragent ? url
    default useragent "Mozilla/5.0 (X11; U; Linux i686; en-US; rv:1.8.0.7) Gecko/20060909 FreeBSD/i386 Firefox/1.5.0.7"
    #
    
    set httpheaders {}
    foreach {name value} $headers {
	lappend httpheaders [qc::http_header $name $value]
    }

    dict2vars [qc::http_curl -nobody 1 -headervar headers -url $url -sslverifypeer 0 -sslverifyhost 0 -timeout $timeout -followlocation 1 -httpheader $httpheaders] headers responsecode curlErrorNumber

    switch $curlErrorNumber {
	0 {
	    switch $responsecode {
		200 { 
		    # OK 
		    return $headers
		}
		404 {return -code error -errorcode CURL "URL NOT FOUND $url"}
		500 {return -code error -errorcode CURL "SERVER ERROR $url"}
		default {return -code error -errorcode CURL "RESPONSE $responsecode while contacting $url"}
	    }
	}
	28 {
	    return -code error -errorcode TIMEOUT "Timeout after $timeout seconds trying to contact $url"
	}
	default {
	    return -code error -errorcode CURL [curl::easystrerror $curlErrorNumber]
	}
    }
}

proc qc::http_exists {args} {
    #| Test if an URL returns a valid response
    # usage http_head ?-timeout timeout? ?-useragent useragent? url
    args $args -timeout 60 -useragent ? -valid_response_codes {100 200} url
    default useragent "Mozilla/5.0 (X11; U; Linux i686; en-US; rv:1.8.0.7) Gecko/20060909 FreeBSD/i386 Firefox/1.5.0.7"
    #
    dict2vars [qc::http_curl  -nobody 1 -headervar headers -url $url -sslverifypeer 0 -sslverifyhost 0 -timeout $timeout -followlocation 1] responsecode curlErrorNumber

    if { [in $valid_response_codes $responsecode] } {
	return true
    } else {
	return false
    }
}

proc qc::http_save {args} {
    #| Save the HTTP response to a file.
    args $args \
        -timeout 60 \
        -headers {} \
        -sslversion tlsv1 \
        -sslverifypeer 0 \
        -sslverifyhost 0 \
        -return_headers_var {} \
        -follow_location 0 \
        -- \
        url \
        file

    set httpheaders {}
    foreach {name value} $headers {
	lappend httpheaders [qc::http_header $name $value]
    }

    dict2vars [qc::http_curl \
                -httpheader $httpheaders \
                -headervar return_headers \
                -timeout $timeout \
                -url $url \
                -file $file \
                -sslverifypeer $sslverifypeer \
                -sslverifyhost $sslverifyhost \
                -sslversion $sslversion \
                -followlocation $follow_location \
              ] return_headers responsecode curlErrorNumber

    if { $responsecode != 200 } {
	file delete $file
    }
    switch $responsecode {
	200 { 
	    # OK 
	}
	404 {return -code error -errorcode CURL "URL NOT FOUND $url"}
	500 {return -code error -errorcode CURL "SERVER ERROR $url"}
	default {return -code error -errorcode CURL "RESPONSE $responsecode while contacting $url"}
    }
    switch $curlErrorNumber {
	0 {
	    # OK
            if { $return_headers_var ne {} } {
                upset 1 $return_headers_var $return_headers
            }
	    return 1
	}
	default {
	    file delete $file
	    return -code error -errorcode CURL [curl::easystrerror $curlErrorNumber]
	}
    }
}

proc qc::http_delete {args} {
    #| Send an HTTP DELETE request and return 1, or a response dict when headers or code are requested.
    args $args \
        -timeout 60 \
        -headers [list] \
        -valid_response_codes [list 200 204] \
        -response_code false \
        -response_headers false \
        -- url

    set http_headers [list]
    foreach {name value} $headers {
        lappend http_headers [qc::http_header $name $value]
    }

    set result [qc::http_curl \
        -customrequest DELETE \
        -headervar return_headers \
        -bodyvar response_body \
        -httpheader $http_headers \
        -timeout $timeout \
        -url $url \
        -sslverifypeer 0 \
        -sslverifyhost 0 \
    ]
    set http_response_code [dict get $result responsecode]
    set curl_error_number [dict get $result curlErrorNumber]

    if { $curl_error_number != 0 } {
        return -code error -errorcode CURL [curl::easystrerror $curl_error_number]
    }

    if { $http_response_code ni $valid_response_codes } {
        switch $http_response_code {
            404 {return -code error -errorcode CURL "URL NOT FOUND $url"}
            500 {return -code error -errorcode CURL "SERVER ERROR $url"}
            default {return -code error -errorcode CURL "RESPONSE $http_response_code while contacting $url"}
        }
    }
    if { !$response_headers && !$response_code } {
        return 1
    }

    set return_headers [dict get $result return_headers]
    set response_body [dict get $result response_body]
    set response [dict create body [encoding convertfrom \
        [qc::http_encoding $return_headers $response_body] $response_body]]
    if { $response_code } {
        dict set response code $http_response_code
    }
    if { $response_headers } {
        dict set response headers $return_headers
    }
    return $response
}

proc qc::http_url_resolve {args} {
    #| Return resolved url after following redirects
    #
    # Misconfigured clickthrough servers may not redirect HEAD requests so always request a body by default
    args $args -timeout 60 -sslversion tlsv1 -nobody 0 -- url

    dict2vars [qc::http_curl -url $url -sslversion $sslversion -sslverifypeer 0 -sslverifyhost 0 -timeout $timeout -followlocation 1 -nobody $nobody -infovar info -bodyvar html] info curlErrorNumber

    switch $curlErrorNumber {
	0 {
	    # OK
	    return [dict get $info effectiveurl]
	}
	default {
	    return -code error -errorcode CURL [curl::easystrerror $curlErrorNumber]
	}
    }    
}

proc qc::http_accept_header_best_mime_type {available_media} {
    #| Returns a mime type from the available media list that is the best match
    #| for the preferences of the Accept header.
    #| If any mime type will suffice then "*/*" is returned.
    #| Returns the empty string if no sufficient match is found.
    
    # TODO specificity.
    set sorted [qc::http_header_sort_values_by_weight [qc::http_header_parse Accept [qc::http_header_get Accept]]]
    if { [llength $sorted] == 0 } {
        return "*/*"
    }
    foreach dict $sorted {
        lassign [split [dict get $dict token] "/"] type subtype
        # If best mime type is "*/*" then let caller know so that they can choose the most suitable type.
        if { $type eq "*" && $subtype eq "*" } {
            return "$type/$subtype"
        }
        foreach item $available_media {
            lassign [split $item "/"] available_type available_subtype
            if { [string match -nocase $type $available_type] && [string match -nocase $subtype $available_subtype] } {
                return $item
            }
        }
    }
    return ""
}

proc qc::http_content_negotiate {available_mime_types} {
    #| Try to find an acceptable mime type to respond to the client with.
    #| Returns a mime type if an acceptable one was found otherwise the empty string.
    set result "" 
    set suffix [string range [file extension [qc::conn_path]] 1 end]
    # Prioritise suffix type because it is a direct request for a resource of that type.
    if { $suffix ne "" } {
        # Check if the suffix type is available and that the client accepts it.
        foreach mime_type $available_mime_types {
            lassign [split $mime_type "/"] type subtype
            if { [string match -nocase $subtype $suffix] && [qc::http_accept_header_best_mime_type [list $mime_type]] ne "" } {
                set result $mime_type
                break
            }
        }
    }

    if { $result eq "" } {
        set result [qc::http_accept_header_best_mime_type $available_mime_types]
    }

    return $result
}
