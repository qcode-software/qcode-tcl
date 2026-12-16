namespace eval qc {
}

proc qc::http_post {args} {
    #| Perform an HTTP POST
    # args is name value name value ... list
    args \
        $args \
        -noproxy \
        -timeout 60 \
        -sslversion tlsv1 \
        -encoding utf-8 \
        -content-type ? \
        -soapaction ? \
        -accept ? \
        -accept_encoding ? \
        -authorization ? \
        -headers {} \
        -data ? \
        -filename ? \
        -valid_response_codes [list 100 200] \
        -response_headers false \
        -response_code false \
        url \
        args

    if { ![info exists data]} {
	set pairs {}
	foreach {name value} $args {
	    lappend pairs "[qc::url_encode $name $encoding]=[qc::url_encode $value $encoding]"
	}
	set data [join $pairs &]
    }

    set httpheaders {}
    if { [info exists authorization] } {
	lappend httpheaders [qc::http_header "Authorization" $authorization]
    }

    if { [info exists content-type] } {
	lappend httpheaders [qc::http_header "Content-Type" ${content-type}]
    }

    if { [info exists accept] } {
	lappend httpheaders [qc::http_header "Accept" $accept]
    }

    if { [info exists soapaction] } {
	lappend httpheaders [qc::http_header "SOAPAction" $soapaction]
    }
    foreach {name value} $headers {
	lappend httpheaders [qc::http_header $name $value]
    }
   
    set curl_args [list \
                      {*}[qc::iif [info exists noproxy] {-proxy ""} {}] \
                      -headervar return_headers \
                      -url $url \
                      -sslverifypeer 0 \
                      -sslverifyhost 0 \
                      -timeout $timeout \
                      -sslversion $sslversion \
                      -bodyvar html \
                      -post 1 \
                      -httpheader $httpheaders \
                   ]

    if { [info exists content-type] && [string match "multipart/*" ${content-type}] } {
        # eg. multipart/formdata
        foreach mimepart $data {
            lappend curl_args -httppost $mimepart
        }
      
    } else {
        # eg. application/x-www-form-urlencoded
        lappend curl_args -postfields $data
    }

    if { [info exists filename] } {
        lappend curl_args -file $filename
    }

    if { [info exists accept_encoding] } {
        lappend curl_args -encoding $accept_encoding
    }

    dict2vars [qc::http_curl {*}$curl_args] return_headers html responsecode curlErrorNumber

    switch $curlErrorNumber {
	0 {
	    if { [in $valid_response_codes $responsecode] } {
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
		# raise an error
		switch $responsecode {
		    404 {return -code error -errorcode CURL "URL NOT FOUND $url"}
		    500 {return -code error -errorcode CURL "SERVER ERROR $url $html"}
		    default {return -code error -errorcode CURL "RESPONSE $responsecode while contacting $url $html"}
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
