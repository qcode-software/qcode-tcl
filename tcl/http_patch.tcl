namespace eval qc {
}

proc qc::http_patch {args} {
    #| Perform an HTTP PATCH.
    # usage http_patch \
    #   ?-valid_response_codes 200? \
    #   ?-header 0? \
    #   ?-timeout timeout? \
    #   ?-data data? \
    #   ?-headers {name value name value ...}? \
    #   url
    args $args \
        -header 0 \
        -timeout 60 \
        -valid_response_codes [list 200] \
        -sslversion tlsv1 \
        -headers {} \
        -data ? \
        -response_headers false \
        -response_code false \
        url

    set httpheaders {}
    foreach {name value} $headers {
        lappend httpheaders [qc::http_header $name $value]
    }

    if { ![info exists data] } {
        error "qc::http:put must have -data specified"
    } else {
        dict2vars \
            [qc::http_curl \
                -header $header \
                -customrequest PATCH \
                -postfields $data \
                -headervar return_headers \
                -url $url \
                -sslverifypeer 0 \
                -sslverifyhost 0 \
                -timeout $timeout \
                -sslversion $sslversion \
                -followlocation 1 \
                -httpheader $httpheaders \
                -bodyvar html \
            ] \
            return_headers \
            html \
            responsecode \
            curlErrorNumber

    }

    switch $curlErrorNumber {
        0 {
            if { $responsecode in $valid_response_codes } {
                set response_body [encoding convertfrom \
                                       [qc::http_encoding $return_headers $html] \
                                       $html]

                if { !$response_headers && !$response_code } {
                    return $response_body
                } else {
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
            }
            switch $responsecode {
                404 {
                    return \
                        -code error \
                        -errorcode CURL \
                        "URL NOT FOUND $url"
                    }
                500 {
                    return \
                        -code error \
                        -errorcode CURL \
                        "SERVER ERROR $url"
                }
                default {
                    return \
                        -code error \
                        -errorcode CURL \
                        "RESPONSE $responsecode while contacting $url"
                }
            }
        }
        28 {
            return \
                -code error \
                -errorcode TIMEOUT \
                "Timeout after $timeout seconds trying to contact $url"
        }
        default {
            return \
                -code error \
                -errorcode CURL \
                [curl::easystrerror $curlErrorNumber]
        }
    }
}
